-- ## DUP A Pagar
WITH BAIXAS AS (
    SELECT
    EMPRESA,
    DUPPAG,
    FORNECEDOR,
    SUM(VALOR) AS VLR,
    SUM(PPDUPPAG.VALOR * CASE WHEN PPDUPPAG.TIPOPAG IN ('P','J') THEN 1 ELSE -1 END) AS PAGO
    FROM PPDUPPAG

    WHERE TIPOPAG = 'P'
   -- AND DTPAGTO <= :DTFIM
   -- AND (IDCTB IS NOT NULL OR TIPOACERTO = 'DP')
    AND 
        (
            EXISTS (
                SELECT
                1
                FROM PPDUPPAD
                 WHERE
                 (PPDUPPAD.EMPRESA = PPDUPPAG.EMPRESA)
                           AND (PPDUPPAD.ESTABFORNECEDOR = PPDUPPAG.ESTABFORNECEDOR)
                           AND (PPDUPPAD.FORNECEDOR = PPDUPPAG.FORNECEDOR)
                           AND (PPDUPPAD.DUPPAG = PPDUPPAG.DUPPAG)
                           AND (PPDUPPAD.SEQPAGTODU = PPDUPPAG.SEQPAGTODU)
                )
             OR
             EXISTS (
                 SELECT
                 1
                 FROM PPADUCM
                 WHERE
                 (PPADUCM.EMPRESA = PPDUPPAG.EMPRESA)
                               AND (PPADUCM.ESTABFORNECEDOR = PPDUPPAG.ESTABFORNECEDOR)
                               AND (PPADUCM.FORNECEDOR = PPDUPPAG.FORNECEDOR)
                               AND (PPADUCM.DUPPAG = PPDUPPAG.DUPPAG)
                               AND (PPADUCM.SEQPAGTODU = PPDUPPAG.SEQPAGTODU)
                )
            OR
            EXISTS (
                SELECT
                1 
                FROM PPDUPPADUP
                WHERE (PPDUPPADUP.EMPRESA         = PPDUPPAG.EMPRESA)
                        AND (PPDUPPADUP.ESTABFORNECEDOR = PPDUPPAG.ESTABFORNECEDOR)
                        AND (PPDUPPADUP.FORNECEDOR         = PPDUPPAG.FORNECEDOR)
                        AND (PPDUPPADUP.DUPPAG             = PPDUPPAG.DUPPAG)
                        AND (PPDUPPADUP.SEQPAGTODU         = PPDUPPAG.SEQPAGTODU)
                )
            OR
            EXISTS (
                SELECT
                1
                FROM PPADUCHE
                WHERE (PPADUCHE.EMPRESA = PPDUPPAG.EMPRESA)
                            AND (PPADUCHE.ESTABFORNECEDOR = PPDUPPAG.ESTABFORNECEDOR)
                            AND (PPADUCHE.FORNECEDOR = PPDUPPAG.FORNECEDOR)
                            AND (PPADUCHE.DUPPAG = PPDUPPAG.DUPPAG)
                            AND (PPADUCHE.SEQPAGTODU = PPDUPPAG.SEQPAGTODU)
            
                )
            OR
            EXISTS (
                SELECT
                1
                FROM PPADUCHR
                WHERE (PPADUCHR.EMPRESA = PPDUPPAG.EMPRESA)
                            AND (PPADUCHR.ESTABFORNECEDOR = PPDUPPAG.ESTABFORNECEDOR)
                            AND (PPADUCHR.FORNECEDOR = PPDUPPAG.FORNECEDOR)
                            AND (PPADUCHR.DUPPAG = PPDUPPAG.DUPPAG)
                            AND (PPADUCHR.SEQPAGTODU = PPDUPPAG.SEQPAGTODU)
                )
        )
    GROUP BY EMPRESA,DUPPAG,FORNECEDOR
),
fazendas AS (
    select
    dados.estab, dados.numerocm, dados.duppag, dados.seqpagamento,
    listagg(distinct c.nome_fazenda, '; ') within group (order by dados.duppag) fazenda
    from(
    select
    r.u_cadfazenda_id, agrp.estab, agrp.seqpagamento, agrp.duppag, nfcab.numerocm
    from u_ratfazenda r
    inner join peditemnfitem p on
        p.estab = r.estab
        and p.numero = r.numero
        and p.serie = r.serie
        and p.seqpedite = r.seqitem
    inner join nfcab on
        nfcab.estab = p.estabnota
        and nfcab.seqnota = p.seqnota
    inner join nfcabagrfin nfagr on
        nfagr.estab = nfcab.estab
        and nfagr.seqnota = nfcab.seqnota
    inner join agrfinduppag agrp on
        agrp.estab = nfagr.estab
        and agrp.seqpagamento = nfagr.seqpagamento
    where r.seqnota = 0
    union all
    select
    r.u_cadfazenda_id, agrp.estab, agrp.seqpagamento, agrp.duppag, nfcab.numerocm
    from u_ratfazenda r
    inner join nfcab on
        nfcab.estab = r.estab
        and nfcab.seqnota = r.seqnota
    inner join nfcabagrfin nfagr on
        nfagr.estab = nfcab.estab
        and nfagr.seqnota = nfcab.seqnota
    inner join agrfinduppag agrp on
        agrp.estab = nfagr.estab
        and agrp.seqpagamento = nfagr.seqpagamento
    where r.seqnota <> 0 
    )dados
    inner join u_cadfazenda c on c.u_cadfazenda_id = dados.u_cadfazenda_id
    group by dados.estab, dados.numerocm, dados.duppag, dados.seqpagamento
)
select
'Duplicatas a Pagar' AS TIPO,
'DPL-P' AS TIPO_DOC,
'PAGAR' AS RECDESP,
FILIAL.REDUZIDO AS FILIAL,
CONTAMOV.NOME AS CLIENTE,
CONTAMOV.NUMEROCM AS NUMEROCM,

(PDUPPAGA.VALOR - COALESCE(BAIXAS.VLR,0)) * -1 AS SALDO, 
       
coalesce(PDUPPAGA.DUPPAG,'SD-O1') AS DOCUMENTO,
       
CASE WHEN CAST(PDUPPAGA.DTVENCTO AS DATE) > CURRENT_DATE THEN 'N' ELSE 'S' END AS VENCIDO,
PDUPPAGA.VALOR * -1 AS VALOR,
(COALESCE(BAIXAS.PAGO,0)) * -1 AS VALORPAGO,
        
PDUPPAGA.DTEMISSAO AS DTEMISSAO,
PDUPPAGA.DTVENCTO AS DTVENCTO,
'N' AS ORIGEMCT,
PREPRESE.REPRESENT || ' - ' || PREPRESE.DESCRICAO REPRESENTANTE,
SYSDATE AS DTFLUXOCX,
COALESCE(PANALITI.DESCRICAO,'Duplicatas a Pagar') AS ANALITICA,
NULL AS TIPOPGTO,
PDUPPAGA.DTVENCTO AS DTVENCORIGINAL,
PDUPPAGA.CENTROCUS||'-'||CE.DESCRICAO AS CENTRO_CUSTO,
FAZENDAS.FAZENDA
FROM PDUPPAGA
 
 LEFT JOIN PREPRESE ON 
    PREPRESE.represent = PDUPPAGA.represent
    AND PREPRESE.empresa = PDUPPAGA.estabrepresent
 
  INNER JOIN CONTAMOV ON CONTAMOV.NUMEROCM = PDUPPAGA.FORNECEDOR
  
  LEFT JOIN PANALITI
    ON PANALITI.ANALITICA = PDUPPAGA.ANALITICA
    AND PANALITI.EMPRESA = PDUPPAGA.ESTABANALITICA
  
  INNER JOIN FILIAL ON FILIAL.ESTAB = PDUPPAGA.EMPRESA
 
  
  LEFT JOIN BAIXAS ON
    BAIXAS.EMPRESA = PDUPPAGA.EMPRESA
    AND BAIXAS.DUPPAG = PDUPPAGA.DUPPAG
    AND BAIXAS.FORNECEDOR = PDUPPAGA.FORNECEDOR
  
LEFT JOIN CENCUSCE CE ON
    CE.CENCUSCOD = PDUPPAGA.CENCUSCOD
    AND CE.CENTROCUS = PDUPPAGA.CENTROCUS

LEFT JOIN AGRFINDUPPAG AGR ON
    AGR.ESTAB  = PDUPPAGA.EMPRESA
    AND AGR.DUPPAG = PDUPPAGA.DUPPAG
    AND AGR.FORNECEDOR = PDUPPAGA.FORNECEDOR
    AND AGR.ESTABFORNECEDOR = PDUPPAGA.ESTABFORNECEDOR

LEFT JOIN NFCABAGRFIN NF ON
    NF.ESTAB = AGR.ESTAB
    AND NF.SEQPAGAMENTO = NF.SEQPAGAMENTO

LEFT JOIN NFCAB on
    NFCAB.ESTAB = NF.ESTAB
    AND NFCAB.SEQNOTA = NF.SEQNOTA
    AND NFCAB.NUMEROCM = PDUPPAGA.FORNECEDOR

LEFT JOIN FAZENDAS ON
    FAZENDAS.ESTAB = PDUPPAGA.EMPRESA
    AND FAZENDAS.DUPPAG = PDUPPAGA.DUPPAG
    AND FAZENDAS.NUMEROCM = PDUPPAGA.FORNECEDOR

  WHERE PDUPPAGA.EMPRESA <> 800
    --AND PDUPPAGA.DTVENCTO BETWEEN CAST('01/01/2000' AS DATE) AND ADD_MONTHS(CURRENT_DATE, 12)
    AND ARREDONDAR(PDUPPAGA.VALOR - COALESCE(BAIXAS.VLR,0),0) >2
	AND NFCAB.CENCUSCOD = 120
  --  AND PDUPPAGA.EMPRESA = 12
