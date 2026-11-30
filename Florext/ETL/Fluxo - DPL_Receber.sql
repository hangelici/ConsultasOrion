-- #### DUP A RECEBER
WITH DPL AS (
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    (VALOR) AS VALOR
    FROM PRDUPRED

    UNION ALL
    
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    (VLRCHEQREC) AS VALOR
    FROM PRDURECH
    
    
    UNION ALL
    
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    VALOR
    FROM PRDUREDUP
    
    UNION ALL
    
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    VALOR
    FROM PRDURECAR
    
    UNION ALL
    
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    VALOR
    FROM PRDUREOUT
    
    UNION ALL
    
    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    VALOR
    FROM PRDURECM
    WHERE TROCO = 'N'
    
),

BAIXAS_DPL AS (

    SELECT
    EMPRESA,
    DUPREC,
    SEQRECBTO,
    SUM(VALOR) AS VALOR
    FROM DPL

    GROUP BY EMPRESA,DUPREC,SEQRECBTO

),
BAIXAS AS (
    SELECT
    PRDUPREC.EMPRESA,
    PRDUPREC.DUPREC,
    SUM(BAIXAS_DPL.VALOR) AS VLR,
    SUM(PRDUPREC.VALOR * CASE WHEN PRDUPREC.TIPOREC IN ('R','J') THEN 1 ELSE -1 END) AS PAGO,
    SUM(CASE WHEN PRDUPREC.TIPOREC IN ('J') THEN BAIXAS_DPL.VALOR ELSE 0 END) JUROS,
    SUM(CASE WHEN PRDUPREC.TIPOREC IN ('R') THEN BAIXAS_DPL.VALOR ELSE 0 END) REC
    FROM PRDUPREC
    
    INNER JOIN BAIXAS_DPL ON 
        BAIXAS_DPL.EMPRESA = PRDUPREC.EMPRESA
        AND BAIXAS_DPL.DUPREC = PRDUPREC.DUPREC
        and BAIXAS_DPL.SEQRECBTO= PRDUPREC.SEQRECBTO

    WHERE TIPOREC IN ('R','J')
    
   
    GROUP BY PRDUPREC.EMPRESA,PRDUPREC.DUPREC
),
NOTAS AS (
    SELECT
    AGR.DUPREC,
    AGR.ESTAB
    FROM NFCAB
    INNER JOIN NFCABAGRFIN on
        NFCABAGRFIN.ESTAB = NFCAB.ESTAB
        AND NFCABAGRFIN.SEQNOTA = NFCAB.SEQNOTA
    INNER JOIN AGRFINDUPREC AGR on
        AGR.ESTAB = NFCABAGRFIN.ESTAB
        AND AGR.SEQPAGAMENTO = NFCABAGRFIN.SEQPAGAMENTO
    WHERE NFCAB.STATUS <> 'C'
    AND NFCAB.CENCUSCOD = '120'
),
CTRNOTA AS
    (
    SELECT DISTINCT
    AGRFINDUPREC.ESTAB,
    AGRFINDUPREC.DUPREC,
     'S' AS CONTRATO
    FROM AGRFINDUPREC
    
     LEFT JOIN NFCABAGRFIN
        ON (AGRFINDUPREC.ESTAB = NFCABAGRFIN.ESTAB)
       AND (AGRFINDUPREC.SEQPAGAMENTO = NFCABAGRFIN.SEQPAGAMENTO)
       
    LEFT JOIN NFITEM
        ON (NFCABAGRFIN.ESTAB = NFITEM.ESTAB)
        AND (NFCABAGRFIN.SEQNOTA = NFITEM.SEQNOTA)

	INNER JOIN CONTRATO ON
	CONTRATO.ESTAB = NFITEM.ESTAB
AND CONTRATO.CONTRATO = NFITEM.CONTRATO
),
fazendas AS (
    select
    dados.estab, dados.numerocm, dados.duprec,
    listagg(distinct c.nome_fazenda, '; ') within group (order by dados.duprec) fazenda
    from(
    select
    r.u_cadfazenda_id, agrr.estab, agrr.duprec, nfcab.numerocm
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
    inner join agrfinduprec agrr on
        agrr.estab = nfagr.estab
        and agrr.seqpagamento = nfagr.seqpagamento
    where r.seqnota = 0
    union all
    select
    r.u_cadfazenda_id, agrr.estab, agrr.duprec, nfcab.numerocm
    from u_ratfazenda r
    inner join nfcab on
        nfcab.estab = r.estab
        and nfcab.seqnota = r.seqnota
    inner join nfcabagrfin nfagr on
        nfagr.estab = nfcab.estab
        and nfagr.seqnota = nfcab.seqnota
    inner join agrfinduprec agrr on
        agrr.estab = nfagr.estab
        and agrr.seqpagamento = nfagr.seqpagamento
    where r.seqnota <> 0
    )dados
    inner join u_cadfazenda c on c.u_cadfazenda_id = dados.u_cadfazenda_id
    group by dados.estab, dados.numerocm, dados.duprec
)

select
'Duplicatas a Receber' AS TIPO,
'DPL-R' AS TIPO_DOC,
'RECEBER' AS RECDESP,
FILIAL.REDUZIDO AS FILIAL,
CONTAMOV.NOME AS CLIENTE,
CONTAMOV.NUMEROCM AS NUMEROCM,

--case when quitada = 'S' then 0 else PSALDODUPREC.PNSALDODUPREC end SALDO,
PDUPREC.VALOR - COALESCE(BAIXAS.REC,0) AS SALDO,

coalesce(PDUPREC.DUPREC,'SD-01') AS DOCUMENTO,
CASE WHEN CAST(PDUPREC.DTVENCTO AS DATE) > CURRENT_DATE THEN 'N' ELSE 'S' END AS VENCIDO,

PDUPREC.VALOR AS VALOR,
         
COALESCE(BAIXAS.REC,0) AS VALORPAGO,
          
PDUPREC.DTEMISSAO AS DTEMISSAO,
PDUPREC.DTVENCTO AS DTVENCTO,

COALESCE(CTRNOTA.CONTRATO,'N') AS ORIGEMCT,
        
           
PREPRESE.REPRESENT || ' - ' || PREPRESE.DESCRICAO REPRESENTANTE,
SYSDATE AS DTFLUXOCX,
COALESCE(PANALITI.DESCRICAO,'Duplicatas a Receber') AS ANALITICA,
		
NULL AS TIPOPGTO,
PDUPREC.DTVENCTO AS DTVENCORIGINAL,
PDUPREC.CENTROCUS||'-'||CE.DESCRICAO AS CENTRO_CUSTO,
FAZENDAS.FAZENDA

from PDUPREC

LEFT JOIN BAIXAS ON
    BAIXAS.EMPRESA = PDUPREC.EMPRESA
    AND BAIXAS.DUPREC = PDUPREC.DUPREC
    
INNER JOIN CONTAMOV ON CONTAMOV.NUMEROCM = PDUPREC.CLIENTE
      
LEFT JOIN PREPRESE ON 
        PREPRESE.represent = PDUPREC.represent
        AND PREPRESE.empresa = PDUPREC.estabrepresent
  
INNER JOIN FILIAL ON FILIAL.ESTAB = PDUPREC.EMPRESA
  
LEFT JOIN PANALITI
    ON PANALITI.ANALITICA = PDUPREC.ANALITICA
    AND PANALITI.EMPRESA = PDUPREC.ESTABANALITICA
 
LEFT JOIN CTRNOTA ON
        CTRNOTA.ESTAB = PDUPREC.EMPRESA
        AND CTRNOTA.DUPREC = PDUPREC.DUPREC

LEFT JOIN CENCUSCE CE ON
    CE.CENCUSCOD = PDUPREC.CENCUSCOD
    AND CE.CENTROCUS = PDUPREC.CENTROCUS

LEFT JOIN FAZENDAS ON
    FAZENDAS.ESTAB = PDUPREC.EMPRESA
    AND FAZENDAS.DUPREC = PDUPREC.DUPREC
    AND FAZENDAS.NUMEROCM = PDUPREC.CLIENTE

WHERE 
--PDUPREC.DUPREC = '3955-1-1' AND 
--PDUPREC.EMPRESA = 12 and
--DUPREC = '212413-1-1'
ARREDONDAR(PDUPREC.VALOR - COALESCE(BAIXAS.REC,0) - COALESCE(DESCPEND,0),0) > 2
and ((PDUPREC.VALOR - COALESCE(BAIXAS.REC,0)) - COALESCE(PDUPREC.DESCONTO,0)) <> 0
AND PDUPREC.SITUACAO <> 39
--AND PDUPREC.DTVENCTO BETWEEN CAST('01/01/2000' AS DATE) AND ADD_MONTHS(CURRENT_DATE, 12) 
AND PDUPREC.EMPRESA <> 800
AND EXISTS (
    SELECT 1 FROM NOTAS
    WHERE NOTAS.ESTAB = PDUPREC.EMPRESA
    AND NOTAS.DUPREC = PDUPREC.DUPREC
)