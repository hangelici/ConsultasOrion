select
-- aprovação cabeçalho
tt.identifier              as id_aprovacao,
tcc.id as id_cliente,
tcc.name 				   as cliente,
tcc.document               as documento,
tph.name                   as fase_atual,
tph.type                   as status_atual,
tt.created_at              as dtcriacao,
tt.due_date                as dt_validade,
tt.assigned_email          as email_responsavel,
tt.tipo_de_cliente,
tt.tipo_de_proposta,
tt.requested_amount        as vlr_solicitado,
tph2.name                  as fase_aprovacao,
tph2.type                  as status_aprovacao,
tta.source_created_at      as dtcriacao_fase,
tta.total_value            as vlr_aprovado,
tta.available_value        as limite_clean,
-- rating vigente no momento da aprovação
ttr.score                  as score,
ttr.score_grade            as score_grade,
ttr.suggested_limit_amount as vlr_sugerido,
ttr.source_created_at      as dt_rating
from os_jobs.tarken_tickets_ticket tt
left join os_jobs.tarken_tickets_phase tph   on tph.id  = tt.current_phase_id
left join os_jobs.tarken_tickets_approval tta on tta.ticket_id = tt.id
left join os_jobs.tarken_tickets_phase tph2  on tph2.id = tta.approval_phase_id
left join os_jobs.tarken_customers_client tcc on tcc.id = tt.related_customer_id
left join os_jobs.tarken_tickets_rating ttr
       on ttr.id = (
            select r.id
            from os_jobs.tarken_tickets_rating r
            where r.ticket_id = tt.id
              and r.source_created_at <= coalesce(tta.source_created_at, now())
            order by r.source_created_at desc, r.id desc
            limit 1
          )
          