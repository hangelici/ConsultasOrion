SELECT
    t.identifier                     AS numero_proposta,
    t.source_created_at              AS data_criacao,
    a.due_date                       AS data_validade,
    cli.id as id_cliente,
    cli.name                         AS nome_cliente,
    cli.document                     AS documento_cliente,
    fa.name                          AS fase_aprovacao,
    ft.name                          AS fase_atual_proposta,
    t.requested_amount               AS valor_solicitado,
    a.total_value                    AS valor_total_aprovado,
    a.source_created_at              AS data_aprovacao,
    -- r.id                             AS id_item,
    MAX(CASE WHEN rc.label = 'Ciclo'              THEN rc.value END) AS ciclo,
    MAX(CASE WHEN rc.label = 'Modalidade'         THEN rc.value END) AS modalidade,
    MAX(CASE WHEN rc.label = 'Cultura'            THEN rc.value END) AS cultura,
    MAX(CASE WHEN rc.label = 'Forma de Pagamento' THEN rc.value END) AS forma_pagamento,
    r.financial_amount               AS valor_aprovado_item
FROM os_jobs.tarken_tickets_ticket t
JOIN os_jobs.tarken_tickets_approval a
      ON a.id = t.last_approval_id          -- somente a aprovação vigente
JOIN os_jobs.tarken_tickets_row r
      ON r.approval_id = a.id               -- itens aprovados
LEFT JOIN os_jobs.tarken_tickets_row_column rc
      ON rc.row_id = r.id
LEFT JOIN os_jobs.tarken_customers_client cli
      ON cli.id = t.related_customer_id
LEFT JOIN os_jobs.tarken_tickets_phase fa
      ON fa.id = a.approval_phase_id
LEFT JOIN os_jobs.tarken_tickets_phase ft
      ON ft.id = t.current_phase_id
WHERE t.deleted_at IS NULL
GROUP BY
    t.identifier, t.source_created_at, a.due_date, cli.name, cli.document,
    fa.name, ft.name, t.requested_amount, a.total_value,
    a.source_created_at, r.id, r.financial_amount
ORDER BY t.source_created_at DESC, t.identifier, r.id;