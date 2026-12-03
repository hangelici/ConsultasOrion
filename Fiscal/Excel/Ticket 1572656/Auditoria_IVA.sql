with base as (
    select
    nfcab.estab,
    nfcab.seqnota,
    nfitem.seqnotaitem,
    nfcab.nota,
    nfcab.chaveacessonfe,
    nfcab.numerocm,
    nfcab.seqendereco,
    nfitem.item,
    nfitem.cfop,
    itemagro.ncm
    from nfcab
    inner join nfcfg on nfcfg.notaconf = nfcab.notaconf
    inner join nfitem on
        nfitem.estab = nfcab.estab
        and nfitem.seqnota = nfcab.seqnota
    inner join itemagro on itemagro.item = nfitem.item
    where nfcfg.entradasaida = 'S'
    and nfcfg.fiscal = 'S'
    and nfcab.dtemissao between :DTINI and :DTFIM
    --and nfcab.dtemissao >= '01/09/2026' 
    --and nfcab.chaveacessonfe = '35261207191228005548550010000015631927889962'
),
impostos as (
    select
    niva.estab, niva.seqnota, niva.seqnotaitem,
    max(case when niva.imposto = 'CBS' then niva.classtrib else null end) classtrib_cbs,
    max(case when niva.imposto = 'IBS' then niva.classtrib else null end) classtrib_ibs,
    max(case when niva.imposto = 'CBS' then niva.cst else null end) cst_cbs,
    max(case when niva.imposto = 'IBS' then niva.cst else null end) cst_ibs,
     max(case when niva.imposto = 'CBS' then niva.valorcbs else null end) valorcbs
    from nfitemimpostoiva niva
    inner join base on
        base.estab = niva.estab
        and base.seqnota = niva.seqnota
        and base.seqnotaitem = niva.seqnotaitem
    group by niva.estab, niva.seqnota, niva.seqnotaitem
)
select
base.estab||'-'||filial.reduzido as filial,
case when impostos.valorcbs <> nsi.cbs_valor then 'ERRO' else 'Ok' end as status_cbs,
case when impostos.valorcbs <> nsi.cbs_valor then impostos.valorcbs - nvl(nsi.cbs_valor,0) else null end as diferenca_cbs,
base.nota,
base.chaveacessonfe,
base.cfop,
base.numerocm as cod_fornecedor,
contamov.nome as nome_fornecedor,
case when contamov.optanteibscbs = 1 then 'Sim' else 'Nao' end as contribuinte_iva,
base.item,
base.ncm,
case 
    when impostos.classtrib_cbs <> nsi.ibs_cbs_class_tributaria 
    or impostos.classtrib_ibs <> nsi.ibs_cbs_class_tributaria  then 'ERRO' else 'Ok' 
end as status_class_trib,
case 
    when impostos.classtrib_cbs <> nsi.ibs_cbs_class_tributaria then 'ERP: '||impostos.classtrib_cbs||' <> XML: '||nsi.ibs_cbs_class_tributaria
    when impostos.classtrib_ibs <> nsi.ibs_cbs_class_tributaria  then 'ERP: '||impostos.classtrib_ibs||' <> XML: '||nsi.ibs_cbs_class_tributaria
    else null
end as diferenca_class_trib,
impostos.classtrib_cbs AS class_trib_erp,
case
    when impostos.cst_cbs <> nsi.ibs_cbs_cst 
    or impostos.cst_ibs <> nsi.ibs_cbs_cst  then 'ERRO' else 'Ok' 
end as status_cst,
case
    when impostos.cst_cbs <> nsi.ibs_cbs_cst then 'ERP: '||impostos.cst_cbs||' <> XML: '||nsi.ibs_cbs_cst
    when impostos.cst_ibs <> nsi.ibs_cbs_cst  then 'ERP: '||impostos.cst_ibs||' <> XML: '||nsi.ibs_cbs_cst
    else null
end as diferenca_cst,
nsi.ibs_cbs_cst as cst_cbs_xml
from base
inner join filial on filial.estab = base.estab
inner join contamov on contamov.numerocm = base.numerocm
left join endereco on
    endereco.numerocm = base.numerocm
    and endereco.seqendereco = base.seqendereco
left join impostos on
    impostos.estab = base.estab
    and impostos.seqnota = base.seqnota
    and impostos.seqnotaitem = base.seqnotaitem
----- fiscal io 
left join u_notassieg_itens nsi on
    nsi.chave = base.chaveacessonfe
    and nsi.seqnotaitem = base.seqnotaitem
    and nsi.estab = base.estab