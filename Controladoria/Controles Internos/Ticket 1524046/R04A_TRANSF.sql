-- R04A_TRANSF
-- Granularidade: 1 linha por evento x item da NF x lote.
-- Eventos: SAIDA (TS), RECEBIMENTO (TE), CANCELAMENTO_SAIDA (TS cancelada), ESTORNO_RECEBIMENTO (TE cancelada).
-- Vínculo TE x TS: FILIAL + NOTA + NUMEROCM
--   TE.ESTAB = TS.FILIAL_NUMEROCM  and  TE.NOTA = TS.NOTA  and  TE.FILIAL_NUMEROCM = TS.ESTAB
--   FILIAL_NUMEROCM = filial cujo CNPJ é o da pessoa (contamov) da nota.
-- Escopo:
--   1) notas TE/TS da loja auditada (mesmo escopo do R02: insumos + :ESTAB) emitidas no período;
--   2) contrapartes dessas notas no outro estabelecimento da transferência, emitidas até :DTFIM
--      (podem ser de outro estabelecimento e/ou anteriores ao período).
with nf_transf as (
    select /*+ INLINE */
    nfcab.estab,
    f_emiss.reduzido,
    nfcab.seqnota,
    nfcab.nota,
    nfcab.chaveacessonfe,
    nfcab.status,
    nfcab.dtemissao,
    u_tipoop.tipoop,
    natoperacao.descricao as natureza_operacao,
    f_pessoa.estab as filial_numerocm,
    case when natitemsaldo.somadiminuinada_item <> 'N' then 'S' else 'N' end as movimenta_estoque,
    nfcab_u.user_origem as usuario_lancamento,
    case
        when u_tempresa.insumos = 'S' and (0 in (:ESTAB) or nfcab.estab in (:ESTAB)) then 'S'
        else 'N'
    end as loja_auditada
    from nfcab
    inner join filial f_emiss on f_emiss.estab = nfcab.estab
    left join u_tempresa on u_tempresa.estab = nfcab.estab
    inner join nfcfg on nfcfg.notaconf = nfcab.notaconf
    inner join natoperacao on
        natoperacao.naturezadaoperacao = nfcfg.naturezadaoperacao
        and natoperacao.entradasaida = nfcfg.entradasaida
    left join natitemsaldo on
        natitemsaldo.naturezadaoperacao = natoperacao.naturezadaoperacao
        and natitemsaldo.entradasaida = natoperacao.entradasaida
        and natitemsaldo.codigosaldo = 2
    inner join nfcfg_u on nfcfg_u.notaconf = nfcfg.notaconf
    inner join u_tipoop on
        u_tipoop.u_tipoop_id = nfcfg_u.u_tipoop_id
        and u_tipoop.tipoop in ('TE','TS')
    inner join contamov on contamov.numerocm = nfcab.numerocm
    left join filial f_pessoa on f_pessoa.cnpj = contamov.cnpjf
    left join nfcab_u on
        nfcab_u.estab = nfcab.estab
        and nfcab_u.seqnota = nfcab.seqnota
    where nfcfg.notaconf not in (1023)
    and nfcab.nota <> 0
),
notas_base as (
    -- notas da loja auditada no período
    select /*+ MATERIALIZE */ *
    from nf_transf
    where dtemissao between :DTINI and :DTFIM
    and loja_auditada = 'S'
),
contrapartes as (
    -- nota correspondente no outro estabelecimento da transferência
    select /*+ MATERIALIZE */ distinct c.*
    from notas_base b
    inner join nf_transf c on
        c.estab = b.filial_numerocm
        and c.nota = b.nota
        and c.filial_numerocm = b.estab
        and c.tipoop <> b.tipoop
    where c.dtemissao <= :DTFIM
    and not (c.loja_auditada = 'S' and c.dtemissao >= :DTINI) -- já está em notas_base
),
notas as (
    select /*+ MATERIALIZE */ * from notas_base
    union all
    select * from contrapartes
),
canc as (
    -- dados do cancelamento das notas
    select
    nfc.estab,
    nfc.seqnota,
    max(nfc.dtcancelamento) as dtcancelamento,
    max(nfc.useridcanc) keep (dense_rank last order by nfc.dtcancelamento) as usuario_canc
    from nfcancelamento nfc
    inner join notas n on
        n.estab = nfc.estab
        and n.seqnota = nfc.seqnota
    group by nfc.estab, nfc.seqnota
),
saida_vinc as (
    -- TE que possuem a TS correspondente (sem filtro de período)
    select
    te.estab,
    te.seqnota
    from notas te
    inner join nf_transf ts on
        ts.estab = te.filial_numerocm
        and ts.nota = te.nota
        and ts.filial_numerocm = te.estab
        and ts.tipoop = 'TS'
    where te.tipoop = 'TE'
    group by te.estab, te.seqnota
),
eventos as (
    -- evento original da nota (saída ou recebimento)
    select
    n.*,
    case when n.tipoop = 'TS' then 'SAIDA' else 'RECEBIMENTO' end as tipo_evento,
    case when n.tipoop = 'TS' then 'SAI' else 'REC' end as sigla_evento,
    case when n.tipoop = 'TS' then 'D' else 'S' end as sentido_mov, -- S = soma, D = diminui
    n.dtemissao as data_hora_evento,
    n.usuario_lancamento as usuario,
    case when n.status = 'C' or canc.seqnota is not null then 'CANCELADA' else 'AUTORIZADA' end as situacao_nf
    from notas n
    left join canc on
        canc.estab = n.estab
        and canc.seqnota = n.seqnota

    union all

    -- evento de cancelamento da nota
    select
    n.*,
    case when n.tipoop = 'TS' then 'CANCELAMENTO_SAIDA' else 'ESTORNO_RECEBIMENTO' end as tipo_evento,
    case when n.tipoop = 'TS' then 'CAN' else 'EST' end as sigla_evento,
    case when n.tipoop = 'TS' then 'S' else 'D' end as sentido_mov,
    canc.dtcancelamento as data_hora_evento,
    canc.usuario_canc as usuario,
    'CANCELADA' as situacao_nf
    from notas n
    inner join canc on
        canc.estab = n.estab
        and canc.seqnota = n.seqnota
),
movto as (
    -- movimento de estoque (saldo físico) gerado pela nota, mesmo critério do R02
    select
    m.estab,
    m.seq,
    m.item,
    to_number(substr(m.ordem_cronologica, instr(m.ordem_cronologica, '-', -1) + 1)) as ordem_item,
    case when m.somadiminui = 'S' then 'S' else 'D' end as sentido_mov,
    min(m.datamovim) as datamovim
    from movitemagro m
    inner join notas n on
        n.estab = m.estab
        and n.seqnota = m.seq
    where m.codigosaldo = 2
    group by
        m.estab,
        m.seq,
        m.item,
        to_number(substr(m.ordem_cronologica, instr(m.ordem_cronologica, '-', -1) + 1)),
        case when m.somadiminui = 'S' then 'S' else 'D' end
)
select
e.estab as cod_loja,
e.reduzido as nome_loja,
case when e.tipoop = 'TS' then 'ORIGEM' else 'DESTINO' end as papel_loja,
case
    when e.tipoop = 'TS' and e.filial_numerocm is not null
        then e.estab || '-' || e.nota || '-' || e.filial_numerocm
    when e.tipoop = 'TE' and sv.seqnota is not null
        then e.filial_numerocm || '-' || e.nota || '-' || e.estab
end as id_transferencia,
e.sigla_evento || '-' || e.estab || '-' || e.seqnota as id_evento,
e.tipo_evento,
e.nota as num_nf,
e.chaveacessonfe as chave_nfe,
e.situacao_nf,
nfitem.seqnotaitem as item_nf,
case
    when row_number() over (
        partition by e.sigla_evento, e.estab, e.seqnota, nfitem.seqnotaitem
        order by nfl.lote, nfl.seqlote
    ) = 1 then 'S' else 'N'
end as linha_principal_item,
nfitem.cfop,
e.natureza_operacao,
f_ori.estab as cod_origem,
f_ori.reduzido as nome_origem,
case
    when ut_ori.insumos = 'S' then 'LOJA'
    when ut_ori.graos = 'S' then 'SILO'
    else 'OUTRO'
end as tipo_origem, -- revisar: classificação CD / ARMAZEM_GERAL
f_dest.estab as cod_destino,
f_dest.reduzido as nome_destino,
case
    when ut_dest.insumos = 'S' then 'LOJA'
    when ut_dest.graos = 'S' then 'SILO'
    else 'OUTRO'
end as tipo_destino, -- revisar: classificação CD / ARMAZEM_GERAL
nfitem.item as cod_produto,
itemagro.descricao as desc_produto,
itemagro.unidade,
nfl.lote,
abs(nvl(nfl.quantidade, nfitem.quantidade)) as qtd,
nfitem.valortotal as valor_item,
e.data_hora_evento,
e.usuario,
mv.seq as id_item_movimento,
mv.estab as cod_estab_movimento,
case
    when e.movimenta_estoque = 'N' then 'SEM_MOVIMENTO'      -- natureza não movimenta saldo físico
    when mv.seq is null then 'NAO_ENCONTRADO'                -- deveria movimentar e não há movimento
    when e.loja_auditada = 'N' then 'OUTRO_ESTABELECIMENTO'  -- movimento na origem/destino que não é a loja auditada
    when mv.datamovim < :DTINI then 'ANTERIOR_AO_R02'        -- loja auditada, antes do período
    when mv.datamovim <= :DTFIM then 'NO_R02'                -- loja auditada, dentro do período (existe no R02)
    else 'NAO_ENCONTRADO'                                    -- revisar: movimento posterior ao período
end as vinculo_movimento
from eventos e
inner join nfitem on
    nfitem.estab = e.estab
    and nfitem.seqnota = e.seqnota
inner join itemagro on itemagro.item = nfitem.item
left join nfitemloteagro nfl on
    nfl.estab = nfitem.estab
    and nfl.seqnota = nfitem.seqnota
    and nfl.seqnotaitem = nfitem.seqnotaitem
left join saida_vinc sv on
    sv.estab = e.estab
    and sv.seqnota = e.seqnota
left join filial f_ori on f_ori.estab = case when e.tipoop = 'TS' then e.estab else e.filial_numerocm end
left join filial f_dest on f_dest.estab = case when e.tipoop = 'TS' then e.filial_numerocm else e.estab end
left join u_tempresa ut_ori on ut_ori.estab = f_ori.estab
left join u_tempresa ut_dest on ut_dest.estab = f_dest.estab
left join movto mv on
    mv.estab = nfitem.estab
    and mv.seq = nfitem.seqnota
    and mv.item = nfitem.item
    and mv.ordem_item = nfitem.seqnotaitem
    and mv.sentido_mov = e.sentido_mov
