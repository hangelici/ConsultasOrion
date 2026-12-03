select
nfcab.estab as cod_loja,
f_emiss.cnpj as cnpj_loja,
filial.reduzido as nome_loja,
case when nfcfg.entradasaida = 'E' then 'ORIGEM' else 'DESTINO' end as papel_loja,
nfcab.seqnota as id_evento,
nfcab.nota as num_nf,
nfcab.nota as id_evento,
filial.estab as filial_numerocm,
nfcab.notaconf,
nfcab.chaveacessonfe,
nfcfg.entradasaida,
natoperacao.descricao as natureza_operacao,
nfcfg.descricao as config,
nfitem.item as cod_produto,
nfitem.cfop,
nfitem.seqnotaitem as item_nf,
itemagro.descricao as desc_produto,
itemagro.unidade,
nfitem.quantidade,
nlote.lote,
nlote.quantidade as lote_qtd,
nfitem.valorunitario * nlote.quantidade as lote_vlr
from nfcab
inner join filial f_emiss on f_emiss.estab = nfcab.estab
inner join u_tempresa on u_tempresa.estab = nfcab.estab and u_tempresa.insumos = 'S'
inner join nfcfg on nfcfg.notaconf = nfcab.notaconf
inner join natoperacao on 
        natoperacao.naturezadaoperacao = nfcfg.naturezadaoperacao
        and natoperacao.entradasaida = nfcfg.entradasaida
left join nfcfg_u on nfcfg_u.notaconf = nfcfg.notaconf
left join u_tipoop on u_tipoop.u_tipoop_id = nfcfg_u.u_tipoop_id
inner join nfitem on
    nfitem.estab = nfcab.estab
    and nfitem.seqnota = nfcab.seqnota
inner join itemagro on itemagro.item = nfitem.item
inner join contamov on contamov.numerocm = nfcab.numerocm
inner join filial on filial.cnpj = contamov.cnpjf
left join nfitemloteagro nlote on
    nlote.estab = nfitem.estab
    and nlote.seqnota = nfitem.seqnota
    and nlote.item = nfitem.item
where
nfcab.dtemissao between :DTINI and :DTFIM
and u_tipoop.tipoop in ('TE','TS')
and nfcfg.notaconf not in (1023)
and nfcab.nota <> 0