/* =====================================================================
   Painel de Gestão de Riscos — Ouro Safra
   Módulo: API de evidências da ficha do achado (Checklist Fácil via sgi-api)
   Versão do módulo: 1.0.0 (08/12/2026) — usado a partir do painel v1.4.4

   Colar este conteúdo na área de JavaScript da aplicação (sem a tag <script>).
   O HTML do painel procura window.GR_EVIDENCIAS no momento do clique em "Ficha";
   por isso não importa se este código é carregado antes ou depois do HTML.

   Contrato exposto em window.GR_EVIDENCIAS:
     buscar(avaliacao, { forcar, itens })  -> Promise<resultado>
        resultado = { avaliacao, porItem: Map(ID_ITEM -> [urls]), gerais: [urls], total, itens, expira (ms), ms, simulado,
                      origem: 'api' (chamou agora) | 'simulado' | 'cache' (memória) | 'compartilhado' (chamada em andamento) }
        itens (opcional) = [{ itemId, name, zona }] — usado só no modo simulado
     emCache(avaliacao) -> resultado válido em memória ou null
     limparCache()
     config  -> configuração ativa (somente leitura)
     versao

   Regras:
   - Uma chamada GET por avaliação; a resposta fica em memória e atende os demais itens.
   - Cliques simultâneos aproveitam a mesma chamada em andamento.
   - Cache expira margemExpiraMin antes do vencimento dos links assinados (X-Amz-Expires),
     no máximo validadeMin.
   - Nada é gravado em localStorage/sessionStorage (os links assinados são credenciais temporárias).
   - NÃO colocar token, senha ou chave em headers: este código é visível no navegador.
   ===================================================================== */
(function () {
  'use strict';

  const CONFIG = Object.freeze({
    ativo: true,
    simular: false,      // true = contingência/homologação: não chama a rede; gera imagens de teste
    url: 'https://sgi-api.ourosafra.com.br/checklist/evaluations/images?evaluationId={avaliacao}',
    timeoutMs: 20000,
    credenciais: 'same-origin',
    headers: Object.freeze({}),
    validadeMin: 300,    // cache máximo: 5 h
    margemExpiraMin: 10  // renova 10 min antes do vencimento dos links
  });

  const CACHE = new Map();
  let chamadas = 0;

  const cod = v => String(v == null ? '' : v).trim().replace(/\.0+$/, '');
  const uniq = a => Array.from(new Set(a));
  const valido = e => !!e && e.st === 'ok' && Date.now() < e.expira;

  function urlDe(aval) { return String(CONFIG.url || '').replace(/\{avaliacao\}/g, encodeURIComponent(aval)); }

  function links(l) {
    return uniq((Array.isArray(l) ? l : []).map(u => String(u || '').trim())
      .filter(u => /^https:\/\//i.test(u) || (CONFIG.simular && /^data:image\//i.test(u))));
  }

  function expiraEm(urls) {
    let fim = Date.now() + CONFIG.validadeMin * 60000;
    urls.forEach(u => {
      try {
        const q = new URL(u).searchParams, d = q.get('X-Amz-Date'), ex = Number(q.get('X-Amz-Expires'));
        if (d && ex) {
          const t = Date.UTC(+d.slice(0, 4), +d.slice(4, 6) - 1, +d.slice(6, 8), +d.slice(9, 11), +d.slice(11, 13), +d.slice(13, 15)) + ex * 1000;
          if (t < fim) fim = t;
        }
      } catch (x) { /* URL sem assinatura: mantém o limite padrão */ }
    });
    return fim - CONFIG.margemExpiraMin * 60000;
  }

  function normaliza(j, aval) {
    if (!j || typeof j !== 'object' || !(Array.isArray(j.zones) || Array.isArray(j.items)))
      throw new Error('Resposta da API fora do formato esperado (zones[].items[].images[]).');
    if (j.evaluationId != null && cod(j.evaluationId) !== cod(aval))
      throw new Error(`A API devolveu a avaliação ${j.evaluationId}, diferente da solicitada (${aval}).`);
    const porItem = new Map();
    const add = it => {
      const id = cod(it && (it.itemId != null ? it.itemId : it.id)), l = links(it && it.images);
      if (id && l.length) porItem.set(id, uniq((porItem.get(id) || []).concat(l)));
    };
    (j.zones || []).forEach(z => ((z && z.items) || []).forEach(add));
    (j.items || []).forEach(add);
    const gerais = links(j.images), todas = Array.from(porItem.values()).flat().concat(gerais);
    return { porItem, gerais, total: todas.length, itens: porItem.size, expira: expiraEm(todas) };
  }

  // Modo simulado: mesmo formato da API, com imagens SVG geradas a partir dos itens informados pelo painel
  function simulada(aval, itens) {
    const zonas = new Map();
    (itens || []).forEach(it => {
      const id = cod(it.itemId); if (!id) return;
      const z = it.zona || 'Sem área'; if (!zonas.has(z)) zonas.set(z, new Map()); if (zonas.get(z).has(id)) return;
      const n = Number(id.slice(-1)) % 4; // 0 a 3 fotos por item
      zonas.get(z).set(id, { itemId: Number(id), name: it.name, images: Array.from({ length: n }, (_, i) => {
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="480" height="300"><rect width="480" height="300" fill="#EADFC4"/><rect x="10" y="10" width="460" height="280" fill="none" stroke="#B07A00" stroke-width="3" stroke-dasharray="10 6"/><text x="240" y="120" font-family="Arial" font-size="22" text-anchor="middle" fill="#6B5E52">IMAGEM DE TESTE ${i + 1}/${n}</text><text x="240" y="160" font-family="Arial" font-size="17" text-anchor="middle" fill="#6B5E52">Avaliação ${aval}</text><text x="240" y="190" font-family="Arial" font-size="17" text-anchor="middle" fill="#6B5E52">Item ${id}</text></svg>`;
        return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
      }) });
    });
    return { evaluationId: Number(aval), images: [], zones: Array.from(zonas).map(([name, m], i) => ({ categoryId: i + 1, name, items: Array.from(m.values()) })) };
  }

  async function chamar(aval, itens) {
    chamadas++;
    if (CONFIG.simular) { await new Promise(ok => setTimeout(ok, 600)); return simulada(aval, itens); }
    const url = urlDe(aval);
    if (!/^(https:\/\/|\/)/i.test(url)) throw new Error('Endpoint da API não configurado (GR_EVIDENCIAS.config.url).');
    const ctl = new AbortController(), tm = setTimeout(() => ctl.abort(), CONFIG.timeoutMs);
    try {
      const resp = await fetch(url, { method: 'GET', headers: Object.assign({ Accept: 'application/json' }, CONFIG.headers), credentials: CONFIG.credenciais, cache: 'no-store', signal: ctl.signal });
      if (!resp.ok) throw new Error(`A API respondeu HTTP ${resp.status}${resp.statusText ? ' ' + resp.statusText : ''}.`);
      try { return await resp.json(); } catch (x) { throw new Error('A API não devolveu um JSON válido.'); }
    } catch (e) {
      if (e && e.name === 'AbortError') throw new Error(`Tempo de resposta esgotado (${Math.round(CONFIG.timeoutMs / 1000)} s).`);
      if (e instanceof TypeError) throw new Error('Falha de rede ou bloqueio de CORS/CSP ao chamar a API.');
      throw e;
    } finally { clearTimeout(tm); }
  }

  const publico = e => ({ avaliacao: e.aval, porItem: e.porItem, gerais: e.gerais, total: e.total, itens: e.itens, expira: e.expira, ms: e.ms, simulado: !!e.simulado });

  function buscar(aval, opt) {
    const o = opt || {}, k = cod(aval);
    if (!CONFIG.ativo) return Promise.reject(new Error('Busca de evidências por API desativada (GR_EVIDENCIAS.config.ativo).'));
    if (!/^\d+$/.test(k)) return Promise.reject(new Error(`Código de avaliação inválido: "${aval}".`));
    const at = CACHE.get(k);
    if (at && !o.forcar) {
      if (at.st === 'carregando') return at.p.then(publico).then(r => Object.assign(r, { origem: 'compartilhado' }));
      if (valido(at)) return Promise.resolve(Object.assign(publico(at), { origem: 'cache' }));
    }
    const e = { st: 'carregando', aval: k }; CACHE.set(k, e);
    const t0 = performance.now();
    e.p = chamar(k, o.itens).then(j => {
      Object.assign(e, normaliza(j, k), { st: 'ok', ms: Math.round(performance.now() - t0), simulado: CONFIG.simular });
      return e;
    }).catch(err => { CACHE.delete(k); throw err; });
    return e.p.then(publico).then(r => Object.assign(r, { origem: CONFIG.simular ? 'simulado' : 'api' }));
  }

  function emCache(aval) { const e = CACHE.get(cod(aval)); return valido(e) ? Object.assign(publico(e), { origem: 'cache' }) : null; }

  window.GR_EVIDENCIAS = Object.freeze({
    versao: '1.0.0',
    config: CONFIG,
    buscar,
    emCache,
    limparCache: () => CACHE.clear(),
    get chamadas() { return chamadas; }
  });
})();