CREATE OR REPLACE
ALGORITHM = UNDEFINED VIEW `dw_os`.`vw_checklist` AS
select
    `cc`.`external_id` AS `id_checklist`,
    `cc`.`name` AS `nome_checklist`,
    `cc`.`subject` AS `assunto`,
    `user`.`name` AS `autor`,
    `setor`.`name` AS `setor`,
    `unit`.`external_id` AS `id_unidade`,
    `unit`.`name` AS `unidade`,
    `categoria`.`external_id` AS `cod_area`,
    `categoria`.`name` AS `area`,
    `tipo_unit`.`name` AS `tipo_unidade`,
    `cidade`.`name` AS `cidade`,
    `estado`.`name` AS `uf`,
    `cev`.`external_id` AS `cod_avaliacao`,
    `cev`.`status` AS `status`,
    convert_tz(`cev`.`started_at`, '+00:00', '-03:00') AS `started_at`,
    convert_tz(`cev`.`concluded_at`, '+00:00', '-03:00') AS `concluded_at`,
    convert_tz(`cev`.`approved_at`, '+00:00', '-03:00') AS `approved_at`,
    convert_tz(`cev`.`last_synced_at`, '+00:00', '-03:00') AS `last_synced_at`,
    convert_tz(`cev`.`schedule_start_date`, '+00:00', '-03:00') AS `schedule_start_date`,
    convert_tz(`cev`.`schedule_end_date`, '+00:00', '-03:00') AS `schedule_end_date`,
    `cev`.`final_comment` AS `final_comment`,
    `cev`.`initial_latitude` AS `initial_latitude`,
    `cev`.`initial_longitude` AS `initial_longitude`,
    `cev`.`final_latitude` AS `final_latitude`,
    `cev`.`final_longitude` AS `final_longitude`,
    `itens`.`external_id` AS `id_item`,
    `itens`.`name` AS `item`,
    cast(coalesce(`resp`.`option_text`, `result`.`text`, `resp`.`option_value`, `result`.`number`,(case when (`result`.`evaluative` = 8) then 'Conforme' when (`result`.`evaluative` = 7) then 'Não Conforme' when (`result`.`evaluative` = 6) then 'Não Aplicável' end)) as char(4000) charset utf8mb4) AS `resposta`,
    cast(`result`.`comment` as char(4000) charset utf8mb4) AS `comentario`,
    `result`.`original_weight` AS `peso`,
    `cev`.`score` AS `resultado`
from
    ((((((((((((`os_jobs`.`checklist_facil_registry_evaluations_evaluation` `cev`
join `os_jobs`.`checklist_facil_registry_evaluations_evaluationdepartment` `cfree` on
    ((`cfree`.`evaluation_id` = `cev`.`external_id`)))
join `os_jobs`.`checklist_facil_registry_organization_department` `setor` on
    ((`setor`.`external_id` = `cfree`.`department_id`)))
join `os_jobs`.`checklist_facil_registry_checklists_checklist` `cc` on
    ((`cc`.`external_id` = `cev`.`checklist_id`)))
join `os_jobs`.`checklist_facil_registry_users_user` `user` on
    ((`user`.`external_id` = `cev`.`user_id`)))
join `os_jobs`.`checklist_facil_registry_organization_unit` `unit` on
    ((`unit`.`external_id` = `cev`.`unit_id`)))
join `os_jobs`.`checklist_facil_registry_organization_unittype` `tipo_unit` on
    ((`tipo_unit`.`external_id` = `unit`.`unit_type_id`)))
join `os_jobs`.`checklist_facil_registry_locations_city` `cidade` on
    ((`cidade`.`external_id` = `unit`.`city_id`)))
join `os_jobs`.`checklist_facil_registry_locations_state` `estado` on
    ((`estado`.`external_id` = `cidade`.`state_id`)))
left join `os_jobs`.`checklist_facil_registry_evaluations_result` `result` on
    ((`result`.`evaluation_id` = `cev`.`external_id`)))
left join `os_jobs`.`checklist_facil_registry_checklists_item` `itens` on
    ((`itens`.`external_id` = `result`.`item_id`)))
left join `os_jobs`.`checklist_facil_registry_checklists_category` `categoria` on
    ((`categoria`.`external_id` = `itens`.`category_id`)))
left join `os_jobs`.`checklist_facil_registry_evaluations_resultselectedoption` `resp` on
    ((`resp`.`result_id` = `result`.`id`)))
where
    ((`setor`.`external_id` = 17757)
        and (not((`cc`.`name` like '%Obra%')))
            and (`cc`.`external_id` in (1012023, 1012051, 1009004))
                and (`cev`.`deleted_reason` is null));