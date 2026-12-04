CREATE OR REPLACE VIEW dw_os.vw_checklist AS
SELECT
    cc.external_id                                       AS id_checklist,
    cc.name                                              AS nome_checklist,
    CAST(cc.subject AS CHAR(4000))                       AS assunto,
    usr.name                                             AS autor,
    setor.name                                           AS setor,
    unit.external_id                                     AS id_unidade,
    unit.name                                            AS unidade,
    categoria.external_id                                AS cod_area,
    categoria.name                                       AS area,
    tipo_unit.name                                       AS tipo_unidade,
    cidade.name                                          AS cidade,
    estado.name                                          AS uf,
    cev.external_id                                      AS cod_avaliacao,
    cev.status,
    CONVERT_TZ(cev.started_at,     '+00:00', '-03:00')   AS started_at,
    CONVERT_TZ(cev.concluded_at,   '+00:00', '-03:00')   AS concluded_at,
    CONVERT_TZ(cev.approved_at,    '+00:00', '-03:00')   AS approved_at,
    CONVERT_TZ(cev.last_synced_at, '+00:00', '-03:00')   AS last_synced_at,
    cev.schedule_start_date,
    cev.schedule_end_date,
    CAST(cev.final_comment AS CHAR(4000))                AS final_comment,
    cev.initial_latitude,
    cev.initial_longitude,
    cev.final_latitude,
    cev.final_longitude,
    itens.external_id                                    AS id_item,
    itens.name                                           AS item,
    CAST(resp.resposta AS CHAR(4000))                    AS resposta,
    CAST(result.comment AS CHAR(4000))                   AS comentario,
    result.original_weight                               AS peso,
    cev.score                                            AS resultado
FROM os_jobs.checklist_facil_registry_checklists_checklist cc
-- avaliação e cadastros: todos opcionais (avaliação em andamento pode não ter todos)
LEFT JOIN os_jobs.checklist_facil_registry_evaluations_evaluation cev
       ON cev.checklist_id = cc.external_id
LEFT JOIN os_jobs.checklist_facil_registry_evaluations_evaluationdepartment cfree
       ON cfree.evaluation_id = cev.external_id
LEFT JOIN os_jobs.checklist_facil_registry_organization_department setor
       ON setor.external_id = cfree.department_id
LEFT JOIN os_jobs.checklist_facil_registry_users_user usr
       ON usr.external_id = cev.user_id
LEFT JOIN os_jobs.checklist_facil_registry_organization_unit unit
       ON unit.external_id = cev.unit_id
LEFT JOIN os_jobs.checklist_facil_registry_organization_unittype tipo_unit
       ON tipo_unit.external_id = unit.unit_type_id
LEFT JOIN os_jobs.checklist_facil_registry_locations_city cidade
       ON cidade.external_id = unit.city_id
LEFT JOIN os_jobs.checklist_facil_registry_locations_state estado
       ON estado.external_id = cidade.state_id
-- resultados e itens: também opcionais (avaliação iniciada pode ainda não ter respostas)
LEFT JOIN os_jobs.checklist_facil_registry_evaluations_result result
       ON result.evaluation_id = cev.external_id
LEFT JOIN os_jobs.checklist_facil_registry_checklists_item itens
       ON itens.external_id = result.item_id
LEFT JOIN os_jobs.checklist_facil_registry_checklists_category categoria
       ON categoria.external_id = itens.category_id
LEFT JOIN (
    SELECT result_id, GROUP_CONCAT(option_text SEPARATOR ' | ') AS resposta
      FROM os_jobs.checklist_facil_registry_evaluations_resultselectedoption
     GROUP BY result_id
) resp ON resp.result_id = result.id
WHERE cc.external_id in (1012023, 1012051, 1009004)
and cev.deleted_reason is null 