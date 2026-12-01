select
-- patrimonio
tcc.id  as id_cliente,
tcc.name,
tcc.document as doc,
pb.source as fonte,
pb.analysis_date as dt_analise,
pb.score,
pb.payment_probability as probabilidade_pagamento,
pb.lawsuits_total as vlr_acao_judiciais,
pb.financial_refin_value as vlr_pendencias_financeiras,
pb.operational_pefin_value as vlr_registro_operacao_fin,
pb.overdue_debts_value as vlr_dividas_vencidas,
pb.protests_total_amount as vlr_protestos,
pb.debts_total_amount as vlr_total_dividas
from os_jobs.tarken_customers_risk_profile_bureau pb
inner join os_jobs.tarken_customers_risk_profile rp on rp.client_id = pb.risk_profile_id
inner join os_jobs.tarken_customers_client tcc on tcc.id = rp.client_id