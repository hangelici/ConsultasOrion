select
-- contatos
tcc.id as id_cliente,
tcc.name as cliente,
tcc.document as doc,
tcc.email,
tcc.phone,
tcc.filial,
ccs.name as nome_contato,
ccs.document as doc_contato
from os_jobs.tarken_customers_client tcc
left join os_jobs.tarken_customers_client_contacts cc on cc.client_id = tcc.id
left join os_jobs.tarken_customers_client_contact ccs on ccs.id = cc.clientcontact_id 