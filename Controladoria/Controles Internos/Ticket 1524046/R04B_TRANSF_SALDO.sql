-- R04B_TRANSF_SALDO
-- Granularidade: 1 linha por ID_TRANSFERENCIA + produto, calculada a partir dos eventos do R04A.
-- Recebimento sem saída vinculada: 1 linha própria, identificada por ID_EVENTO.
-- Os CTEs nf_transf ... eventos são os mesmos do R04A_TRANSF (manter sincronizados),
-- com as diferenças marcadas com [R04B]:
--   * escopo ampliado (ts_escopo): TS de qualquer data até :DTFIM em que a loja auditada é
--     origem ou destino, para trazer transferências em aberto de períodos anteriores/em trânsito;
--   * cancelamentos posteriores a :DTFIM são ignorados (saldo na posição);
--   * transferências sem evento no período só aparecem se ainda estiverem em aberto.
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
ts_escopo as (
    -- [R04B] TS de qualquer data até :DTFIM em que a loja auditada é origem ou destino,
    -- não canceladas: candidatas a saldo pendente de períodos anteriores / em trânsito
    select /*+ MATERIALIZE */ t.*
    from nf_transf t
    left join u_tempresa ut_dest on ut_dest.estab = t.filial_numerocm
    where t.tipoop = 'TS'
    and t.dtemissao <= :DTFIM
    and nvl(t.status, 'x') <> 'C'
    and not exists (
        select 1 from nfcancelamento nfc
        where nfc.estab = t.estab
        and nfc.seqnota = t.seqnota
        and trunc(nfc.dtcancelamento) <= :DTFIM
    )
    and (
        t.loja_auditada = 'S'
        or (ut_dest.insumos = 'S' and (0 in (:ESTAB) or t.filial_numerocm in (:ESTAB)))
    )
),
contrapartes as (
    -- nota correspondente no outro estabelecimento da transferência
    select /*+ MATERIALIZE */ distinct c.*
    from (
        select * from notas_base
        union all
        select * from ts_escopo
    ) b
    inner join nf_transf c on
        c.estab = b.filial_numerocm
        and c.nota = b.nota
        and c.filial_numerocm = b.estab
        and c.tipoop <> b.tipoop
    where c.dtemissao <= :DTFIM
),
notas as (
    -- union (distinct) elimina as notas que aparecem em mais de um conjunto
    select /*+ MATERIALIZE */ * from notas_base
    union
    select * from ts_escopo
    union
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
    where trunc(canc.dtcancelamento) <= :DTFIM -- [R04B] saldo na posição: ignora cancelamento posterior
),
r04a as (
    -- eventos do R04A por item da NF x lote
    select
    e.estab,
    e.tipoop,
    e.status,
    e.loja_auditada,
    e.tipo_evento,
    e.data_hora_evento,
    case
        when e.tipoop = 'TS' and e.filial_numerocm is not null
            then e.estab || '-' || e.nota || '-' || e.filial_numerocm
        when e.tipoop = 'TE' and sv.seqnota is not null
            then e.filial_numerocm || '-' || e.nota || '-' || e.estab
    end as id_transferencia,
    -- id do evento original da nota (agrupa recebimento e seu estorno)
    case when e.tipoop = 'TS' then 'SAI' else 'REC' end || '-' || e.estab || '-' || e.seqnota as id_evento_nota,
    case when e.tipoop = 'TS' then e.estab else e.filial_numerocm end as cod_origem,
    case when e.tipoop = 'TS' then e.filial_numerocm else e.estab end as cod_destino,
    nfitem.item as cod_produto,
    nvl(nfl.lote, '#SEM_LOTE') as lote,
    abs(nvl(nfl.quantidade, nfitem.quantidade)) as qtd
    from eventos e
    inner join nfitem on
        nfitem.estab = e.estab
        and nfitem.seqnota = e.seqnota
    left join nfitemloteagro nfl on
        nfl.estab = nfitem.estab
        and nfl.seqnota = nfitem.seqnota
        and nfl.seqnotaitem = nfitem.seqnotaitem
    left join saida_vinc sv on
        sv.estab = e.estab
        and sv.seqnota = e.seqnota
),
r04a_chave as (
    select /*+ MATERIALIZE */
    r.*,
    nvl(r.id_transferencia, r.id_evento_nota) as chave,
    case r.tipo_evento
        when 'SAIDA' then r.qtd
        when 'CANCELAMENTO_SAIDA' then -r.qtd
        else 0
    end as qtd_env,
    case r.tipo_evento
        when 'RECEBIMENTO' then r.qtd
        when 'ESTORNO_RECEBIMENTO' then -r.qtd
        else 0
    end as qtd_rec
    from r04a r
),
diverg_lote as (
    -- por lote: o que foi recebido acima do enviado (lote não enviado conta integralmente)
    select
    chave,
    cod_produto,
    sum(greatest(qtd_rec_lote - qtd_env_lote, 0)) as qtd_divergencia_lote
    from (
        select chave, cod_produto, lote,
        sum(qtd_env) as qtd_env_lote,
        sum(qtd_rec) as qtd_rec_lote
        from r04a_chave
        group by chave, cod_produto, lote
    )
    group by chave, cod_produto
),
saldo as (
    select
    chave,
    cod_produto,
    max(id_transferencia) as id_transferencia,
    max(cod_origem) as cod_origem,
    max(cod_destino) as cod_destino,
    sum(qtd_env) as qtd_enviada,
    sum(qtd_rec) as qtd_recebida,
    count(case when tipo_evento = 'SAIDA' then 1 end) as qtd_linhas_saida,
    count(distinct case when tipo_evento = 'RECEBIMENTO' then id_evento_nota end) as qtd_recebimentos,
    min(case when tipo_evento = 'SAIDA' then data_hora_evento end) as data_primeira_saida,
    min(case when tipo_evento = 'RECEBIMENTO' then data_hora_evento end) as data_primeiro_recebimento,
    max(case when tipo_evento = 'RECEBIMENTO' then data_hora_evento end) as data_ultimo_recebimento,
    max(case when tipo_evento = 'SAIDA' then status end) as status_saida,
    max(case when tipo_evento = 'RECEBIMENTO' then status end) as status_recebimento,
    max(case when trunc(data_hora_evento) >= :DTINI then 1 else 0 end) as tem_evento_periodo
    from r04a_chave
    group by chave, cod_produto
),
situacao as (
    select
    s.*,
    s.qtd_enviada - s.qtd_recebida as qtd_pendente,
    case
        when s.qtd_linhas_saida = 0 then 'RECEBIMENTO_SEM_SAIDA'
        when s.qtd_recebida > s.qtd_enviada then 'RECEBIDA_A_MAIOR'
        when s.qtd_enviada = 0 then 'CANCELADA'
        when s.qtd_recebida <= 0 then 'SEM_RECEBIMENTO'
        when s.qtd_recebida < s.qtd_enviada then 'PARCIAL'
        else 'CONCLUIDA'
    end as situacao_transferencia
    from saldo s
)
select
f_loja.estab as cod_loja,
f_loja.reduzido as nome_loja,
case
    when ut_ori.insumos = 'S' and (0 in (:ESTAB) or s.cod_origem in (:ESTAB)) then 'ORIGEM'
    else 'DESTINO'
end as papel_loja,
s.id_transferencia,
case when s.id_transferencia is null then s.chave end as id_evento,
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
s.cod_produto,
itemagro.descricao as desc_produto,
itemagro.unidade,
s.qtd_enviada,
s.qtd_recebida,
s.qtd_pendente,
nvl(d.qtd_divergencia_lote, 0) as qtd_divergencia_lote,
s.situacao_transferencia,
s.qtd_recebimentos,
s.data_primeira_saida,
s.data_ultimo_recebimento,
case
    when s.situacao_transferencia in ('CONCLUIDA','CANCELADA') then null
    -- data_hora_evento vira TIMESTAMP no union (dtcancelamento); cast para DATE evita INTERVAL
    else trunc(cast(:DTFIM as date) - cast(nvl(s.data_primeira_saida, s.data_primeiro_recebimento) as date))
end as dias_pendente,
nvl(s.status_saida, s.status_recebimento) as status -- revisar: status da NF (TS, ou TE quando não há saída)
from situacao s
inner join itemagro on itemagro.item = s.cod_produto
left join diverg_lote d on
    d.chave = s.chave
    and d.cod_produto = s.cod_produto
left join filial f_ori on f_ori.estab = s.cod_origem
left join filial f_dest on f_dest.estab = s.cod_destino
left join u_tempresa ut_ori on ut_ori.estab = s.cod_origem
left join u_tempresa ut_dest on ut_dest.estab = s.cod_destino
-- loja auditada: origem quando auditada, senão destino
left join filial f_loja on f_loja.estab =
    case
        when ut_ori.insumos = 'S' and (0 in (:ESTAB) or s.cod_origem in (:ESTAB)) then s.cod_origem
        else s.cod_destino
    end
-- transferências sem evento no período só aparecem se ainda estiverem em aberto na posição
where s.tem_evento_periodo = 1
   or s.situacao_transferencia not in ('CONCLUIDA','CANCELADA')
