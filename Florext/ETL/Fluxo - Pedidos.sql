--- #### PEIDOS DE COMPRA
WITH PEDNOTA AS (
    SELECT
    P.ESTAB,
    P.SERIE,
    P.NUMERO,
    P.SEQPEDITE,
    SUM(P.QUANTIDADE) AS QTDBAIXADO
    FROM PEDITEMNFITEM P
    
    INNER JOIN PEDCAB ON 
        PEDCAB.ESTAB = P.ESTAB
        AND PEDCAB.SERIE = P.SERIE
        AND PEDCAB.NUMERO = P.NUMERO
    
    WHERE PEDCAB.STATUS <> 'C'
    AND PEDCAB.CENCUSCOD  = 120
    
    GROUP BY
    P.ESTAB, P.SERIE, P.NUMERO, P.SEQPEDITE
),

PEDIDOS AS (

    SELECT
    PEDITEM.ESTAB,
    PEDITEM.SERIE,
    PEDITEM.NUMERO,
    SUM(PEDITEM.VALOR) AS VLR,
    SUM(
    ARREDONDAR( 
    
    (COALESCE(PEDITEM.QUANTIDADE,0) - COALESCE(PEDITEM.CANCELADO,0) - COALESCE(QTDBAIXADO,0)) *
    
      DIVIDE(
        COALESCE(PEDITEM.VALOR, 0),(COALESCE(PEDITEM.QUANTIDADE,0) - COALESCE(CANCELADO,0))
        ), 
        
        3)
        )   AS SALDO_VLR
        
        
    FROM PEDITEM
    
    INNER JOIN PEDCAB ON 
        PEDCAB.ESTAB = PEDITEM.ESTAB
        AND PEDCAB.SERIE = PEDITEM.SERIE
        AND PEDCAB.NUMERO = PEDITEM.NUMERO
    
    LEFT JOIN PEDNOTA ON
        PEDNOTA.ESTAB = PEDITEM.ESTAB
        AND PEDNOTA.SERIE = PEDITEM.SERIE
        AND PEDNOTA.NUMERO = PEDITEM.NUMERO
        AND PEDNOTA.SEQPEDITE = PEDITEM.SEQPEDITE
    
    WHERE
    PEDCAB.STATUS <> 'C' 
    AND PEDCAB.CENCUSCOD = 120
    
     GROUP BY
    PEDITEM.ESTAB,
    PEDITEM.SERIE,
    PEDITEM.NUMERO
    
     HAVING SUM(PEDITEM.QUANTIDADE - COALESCE(PEDITEM.CANCELADO,0)) >0
)
SELECT
                    CASE WHEN PEDCFG.ENTRADASAIDA <> 'S' THEN 'Pedidos de Compra' ELSE 'Pedidos de Venda' end AS TIPO,
                    CASE WHEN PEDCFG.ENTRADASAIDA <> 'S' THEN 'PC-C'  else 'PV' END AS TIPO_DOC,
                    CASE WHEN PEDCFG.ENTRADASAIDA <> 'S' THEN 'PAGAR'  else 'RECEBER' END AS RECDESP,
                    
                    FILIAL.REDUZIDO AS FILIAL,
                    CONTAMOV.NOME AS CLIENTE,
                    CONTAMOV.NUMEROCM AS NUMEROCM,
                    (CASE WHEN PEDCAB.MOEDA <> 0 THEN ULTVALORMOEDA(PEDCAB.MOEDA,CURRENT_DATE) ELSE 1 END)*PEDIDOS.SALDO_VLR *-1 AS SALDO,
                    coalesce(CAST(PEDCAB.NUMERO AS VARCHAR(20)),'SD-01') DOCUMENTO,
                    
                      CASE WHEN
                          COALESCE(pedcabpgto.prazopagamento, PEDCAB.DTPRAZOPAGTO) > CURRENT_DATE
                          THEN 'N' ELSE 'S'
                      END AS VENCIDO,
                      
                        PEDCAB.valormercadoria*-1 AS VALOR,
                        --(COALESCE(PEDCABPGTO.valorpagamento, PEDCAB.valormercadoria)) AS VALOR,
                        (PEDCAB.valormercadoria - PEDIDOS.SALDO_VLR) *-1  AS VALORPAGO,
                        PEDCAB.DTEMISSAO AS DTEMISSAO,
                        
                    COALESCE(pedcabpgto.prazopagamento, PEDCAB.DTPRAZOPAGTO)  DTVENCTO,  
                        
                    'N' AS ORIGEMCT,
                  
                    
                    PREPRESE.REPRESENT || ' - ' || PREPRESE.DESCRICAO REPRESENTANTE,
					SYSDATE AS DTFLUXOCX,
                    
                    COALESCE(PEDCFG.DESCRICAO,'Pedidos de Compra') AS ANALITICA,
                                        
                    NULL AS TIPOPGTO,
                    
                   COALESCE(pedcabpgto.prazopagamento, PEDCAB.DTPRAZOPAGTO) AS  DTVENCORIGINAL,
PEDCAB.CENTROCUS||'-'||CE.DESCRICAO AS CENTRO_CUSTO
                    
                FROM PEDCAB
                
                INNER JOIN PEDIDOS
                    ON PEDIDOS.NUMERO = PEDCAB.NUMERO
                    AND PEDIDOS.SERIE = PEDCAB.SERIE
                    AND PEDIDOS.ESTAB =  PEDCAB.ESTAB
                    
                INNER JOIN PEDCFG ON PEDCFG.PEDIDOCONF = PEDCAB.PEDIDOCONF --AND PEDCFG.ENTRADASAIDA = 'S'
                
                LEFT JOIN PEDCABPGTO
                ON PEDCABPGTO.estab = PEDCAB.estab
                AND PEDCABPGTO.serie = PEDCAB.serie
                AND PEDCABPGTO.numero = PEDCAB.numero
                
                INNER JOIN FILIAL ON FILIAL.estab = PEDCAB.estab
                INNER JOIN CONTAMOV ON CONTAMOV.numerocm = PEDCAB.pessoa
         
                LEFT JOIN PREPRESE
                    ON PREPRESE.empresa = PEDCAB.representestab
                    AND PREPRESE.represent = PEDCAB.represent

				LEFT JOIN CENCUSCE CE ON
                CE.CENCUSCOD = PEDCAB.CENCUSCOD
                AND CE.CENTROCUS = PEDCAB.CENTROCUS
                
                
                WHERE 
              PEDCAB.ESTAB <> 800
                --AND COALESCE(PEDCABPGTO.PRAZOPAGAMENTO , PEDCAB.DTPRAZOPAGTO) BETWEEN CAST('01/01/2000' AS DATE) AND ADD_MONTHS(CURRENT_DATE, 12)
                --AND PEDCAB.DTEMISSAO BETWEEN CAST('01/01/2000' AS DATE) AND CURRENT_DATE
                AND PEDCAB.status <> 'C' 
				 AND PEDCAB.CENCUSCOD = 120