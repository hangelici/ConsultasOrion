select
-- cliente
cli.id                          as id_cliente,
cli.name                        as nome_cliente,
cli.document                    as documento,
cli.type                        as tipo_cliente,
cli.filial,
-- perfil de risco
rp.last_analysis_at             as dt_ultima_analise,
rp.consent_status               as status_consentimento,
rp.revenue_status               as status_faturamento,
rp.total_debts_cpr              as total_dividas_cpr,
rp.total_debts_sisbacen         as total_dividas_sisbacen,
rp.extra,
-- consolidação patrimonial
ac.urban_value                  as vlr_imoveis_urbanos,
ac.rural_value                  as vlr_imoveis_rurais,
ac.equipment_value              as vlr_equipamentos,
ac.livestock_value              as vlr_rebanho,
ac.financial_assets_value       as vlr_ativos_financeiros,
ac.others_assets_value          as vlr_outros_ativos,
ac.observation                  as obs_patrimonio,
-- ESG
esg.criminal_status             as esg_status_criminal,
esg.labor_slavery_status        as esg_trabalho_escravo,
esg.soy_moratorium_cpf          as esg_moratoria_soja_cpf,
esg.moratorium_status           as esg_status_moratoria,
esg.car_situation               as esg_situacao_car,
esg.deforestation_status        as esg_desmatamento,
esg.restriction_status          as esg_restricao,
esg.overlay_status              as esg_sobreposicao,
esg.esg_issues_count            as esg_qtd_apontamentos,
esg.esg_checks_count            as esg_qtd_verificacoes,
-- protestos (consolidado)
pr.qtd_protestos,
pr.vlr_total_protestos,
-- telefones (consolidado)
ph.telefones
from os_jobs.tarken_customers_risk_profile rp
join os_jobs.tarken_customers_client cli
       on cli.id = rp.client_id
left join os_jobs.tarken_customers_risk_profile_asset_consolidation ac
       on ac.risk_profile_id = rp.client_id
left join os_jobs.tarken_customers_risk_profile_esg esg
       on esg.risk_profile_id = rp.client_id
left join (
    select risk_profile_id,
           count(*)   as qtd_protestos,
           sum(value) as vlr_total_protestos
    from os_jobs.tarken_customers_risk_profile_protest
    group by risk_profile_id
) pr on pr.risk_profile_id = rp.client_id
left join (
    select risk_profile_id,
           group_concat(distinct number order by number separator ' | ') as telefones
    from os_jobs.tarken_customers_risk_profile_phone
    group by risk_profile_id
) ph on ph.risk_profile_id = rp.client_id;