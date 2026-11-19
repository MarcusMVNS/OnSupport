// Motor de cascateamento de IA com provedores 100% gratuitos.
//
// Cada provedor expõe uma API compatível com OpenAI Chat Completions. A cascata
// percorre provedor → modelo na ordem configurada e só aceita uma resposta
// depois que ela passa pela validação do contrato. Qualquer falha (limite,
// chave inválida, modelo removido, timeout, JSON inválido ou fora do contrato)
// faz a cascata seguir para a próxima opção. Se nenhuma responder, o chamador
// decide se usa o fallback local (mock).

export type ProvedorId =
  | 'groq'
  | 'gemini'
  | 'mistral'
  | 'openrouter'
  | 'cloudflare'
  | 'ollama'

export type Provedor = {
  id: ProvedorId
  url: string
  chave: string | null
  modelos: string[]
  /** Envia response_format json_object (removido automaticamente se recusado). */
  modoJson: boolean
  /** Parâmetros opcionais específicos do provedor (removidos se recusados). */
  extras: Record<string, unknown>
  cabecalhos: Record<string, string>
}

export type ConfiguracaoCascata = {
  provedores: Provedor[]
  usarMock: boolean
  timeoutMs: number
  orcamentoMs: number
}

export type Tarefa = {
  nome: string
  sistema: string
  usuario: string
  maxTokens: number
}

export type Tentativa = {
  alvo: string
  resultado:
    | 'ok'
    | 'pulado_bloqueio'
    | 'limite'
    | 'autenticacao'
    | 'modelo_indisponivel'
    | 'requisicao_invalida'
    | 'erro_servidor'
    | 'timeout'
    | 'rede'
    | 'resposta_invalida'
    | 'contrato_invalido'
  status?: number
  ms: number
}

export type SucessoCascata<T> = {
  valor: T
  modelo: string
  entrada: number
  saida: number
  tentativas: Tentativa[]
}

export type FalhaCascata = { valor: null; tentativas: Tentativa[] }

type Ambiente = (nome: string) => string | undefined

const ORDEM_PADRAO = 'groq,gemini,mistral,openrouter,cloudflare,ollama,mock'

const MODELOS_PADRAO: Record<ProvedorId, string> = {
  groq: 'llama-3.3-70b-versatile,openai/gpt-oss-120b,llama-3.1-8b-instant',
  gemini: 'gemini-3.5-flash-lite,gemini-3.8-flash,gemini-3.1-flash-lite',
  mistral: 'mistral-small-latest',
  openrouter: 'openrouter/free',
  cloudflare: '@cf/meta/llama-3.3-70b-instruct-fp8-fast',
  ollama: 'qwen2.5:7b',
}

function lista(valor: string | undefined, padrao: string): string[] {
  return [
    ...new Set(
      (valor?.trim() ? valor : padrao)
        .split(',')
        .map((item) => item.trim())
        .filter(Boolean),
    ),
  ]
}

function inteiro(valor: string | undefined, padrao: number, min: number, max: number) {
  const numero = Number(valor ?? padrao)
  return Math.min(Math.max(Number.isFinite(numero) ? numero : padrao, min), max)
}

/** Somente o roteador gratuito ou modelos com sufixo `:free` são aceitos. */
export function modeloOpenRouterGratuito(modelo: string): boolean {
  return modelo === 'openrouter/free' || modelo.endsWith(':free')
}

function montarProvedor(id: ProvedorId, env: Ambiente): Provedor | null {
  const modelos = (variavel: string, legado?: string) =>
    lista(env(variavel) ?? (legado ? env(legado) : undefined), MODELOS_PADRAO[id])
  const base = { modoJson: true, extras: {}, cabecalhos: {} }

  switch (id) {
    case 'groq': {
      const chave = env('GROQ_API_KEY')
      if (!chave) return null
      return {
        ...base,
        id,
        chave,
        url: 'https://api.groq.com/openai/v1/chat/completions',
        modelos: modelos('GROQ_MODELS'),
      }
    }
    case 'gemini': {
      const chave = env('GEMINI_API_KEY')
      if (!chave) return null
      const esforco = (env('GEMINI_REASONING_EFFORT') ?? 'low').trim().toLowerCase()
      return {
        ...base,
        id,
        chave,
        url: 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
        modelos: modelos('GEMINI_MODELS'),
        extras: esforco && esforco !== 'off' ? { reasoning_effort: esforco } : {},
      }
    }
    case 'mistral': {
      const chave = env('MISTRAL_API_KEY')
      if (!chave) return null
      return {
        ...base,
        id,
        chave,
        url: 'https://api.mistral.ai/v1/chat/completions',
        modelos: modelos('MISTRAL_MODELS'),
      }
    }
    case 'openrouter': {
      const chave = env('OPENROUTER_API_KEY')
      if (!chave) return null
      const todos = modelos('OPENROUTER_MODELS', 'OPENROUTER_MODEL')
      const gratuitos = todos.filter(modeloOpenRouterGratuito)
      const recusados = todos.filter((modelo) => !modeloOpenRouterGratuito(modelo))
      if (recusados.length) {
        console.warn(`[ia] Modelos pagos do OpenRouter ignorados: ${recusados.join(', ')}`)
      }
      if (!gratuitos.length) return null
      return {
        ...base,
        id,
        chave,
        url: 'https://openrouter.ai/api/v1/chat/completions',
        modelos: gratuitos,
        cabecalhos: { 'X-Title': 'OnSupport' },
      }
    }
    case 'cloudflare': {
      const conta = env('CLOUDFLARE_ACCOUNT_ID')
      const chave = env('CLOUDFLARE_API_TOKEN')
      if (!conta || !chave) return null
      return {
        ...base,
        id,
        chave,
        url: `https://api.cloudflare.com/client/v4/accounts/${encodeURIComponent(conta)}/ai/v1/chat/completions`,
        modelos: modelos('CLOUDFLARE_MODELS'),
      }
    }
    case 'ollama': {
      const url = env('OLLAMA_BASE_URL')
      if (!url) return null
      return {
        ...base,
        id,
        chave: env('OLLAMA_API_KEY') ?? null,
        url: `${url.replace(/\/+$/, '')}/v1/chat/completions`,
        modelos: modelos('OLLAMA_MODELS', 'OLLAMA_MODEL'),
      }
    }
  }
}

export function carregarConfiguracao(env: Ambiente = (nome) => Deno.env.get(nome)): ConfiguracaoCascata {
  const ordem = lista(env('AI_PROVIDER_ORDER'), ORDEM_PADRAO).map((item) => item.toLowerCase())
  const provedores: Provedor[] = []
  for (const item of ordem) {
    // Aceita o nome antigo usado no rascunho anterior.
    const id = (item === 'openrouter_free' ? 'openrouter' : item) as ProvedorId
    if (!(id in MODELOS_PADRAO)) {
      if (item !== 'mock') console.warn(`[ia] Provedor desconhecido ignorado: ${item}`)
      continue
    }
    if (provedores.some((provedor) => provedor.id === id)) continue
    const provedor = montarProvedor(id, env)
    if (provedor && provedor.modelos.length) provedores.push(provedor)
  }
  return {
    provedores,
    usarMock: ordem.includes('mock'),
    timeoutMs: inteiro(env('AI_REQUEST_TIMEOUT_MS'), 12000, 3000, 30000),
    orcamentoMs: inteiro(env('AI_TOTAL_BUDGET_MS'), 35000, 5000, 120000),
  }
}

// ---------------------------------------------------------------------------
// Bloqueio temporário (circuit breaker). A instância da Edge Function costuma
// ser reaproveitada entre requisições; enquanto estiver viva, ela evita chamar
// de novo um provedor que acabou de devolver limite ou chave inválida.

const bloqueios = new Map<string, number>()
const semParametrosOpcionais = new Set<string>()

export function reiniciarEstadoCascata() {
  bloqueios.clear()
  semParametrosOpcionais.clear()
}

function bloquear(chave: string, ms: number, agora: number) {
  bloqueios.set(chave, Math.max(bloqueios.get(chave) ?? 0, agora + Math.min(ms, 15 * 60_000)))
}

function bloqueado(chave: string, agora: number): boolean {
  const ate = bloqueios.get(chave)
  if (ate === undefined) return false
  if (ate > agora) return true
  bloqueios.delete(chave)
  return false
}

function lerRetryAfter(valor: string | null, agora: number): number | null {
  if (!valor) return null
  const segundos = Number(valor)
  if (Number.isFinite(segundos)) return Math.max(segundos * 1000, 1000)
  const data = Date.parse(valor)
  return Number.isFinite(data) ? Math.max(data - agora, 1000) : null
}

// ---------------------------------------------------------------------------
// Extração tolerante de JSON: modelos gratuitos às vezes devolvem cercas de
// código, blocos <think> ou texto antes/depois do objeto.

export function extrairJson(texto: string): unknown {
  const limpo = texto
    .replace(/<think>[\s\S]*?<\/think>/gi, '')
    .replace(/```(?:json)?/gi, '')
    .trim()
  try {
    return JSON.parse(limpo)
  } catch {
    const inicio = limpo.indexOf('{')
    const fim = limpo.lastIndexOf('}')
    if (inicio < 0 || fim <= inicio) throw new Error('JSON ausente na resposta')
    return JSON.parse(limpo.slice(inicio, fim + 1))
  }
}

function textoDaResposta(payload: Record<string, unknown>): string | null {
  const escolhas = Array.isArray(payload.choices) ? payload.choices : []
  const mensagem = (escolhas[0] as { message?: { content?: unknown } } | undefined)?.message
  const conteudo = mensagem?.content
  if (typeof conteudo === 'string') return conteudo
  if (Array.isArray(conteudo)) {
    const partes = conteudo
      .map((parte) => (parte && typeof parte === 'object' ? (parte as { text?: unknown }).text : null))
      .filter((parte): parte is string => typeof parte === 'string')
    return partes.length ? partes.join('') : null
  }
  return null
}

type Dependencias = {
  fetch: typeof fetch
  agora: () => number
}

const dependenciasPadrao: Dependencias = {
  fetch: (...args) => fetch(...args),
  agora: () => Date.now(),
}

type RespostaHttp =
  | { tipo: 'ok'; payload: Record<string, unknown> }
  | { tipo: 'http'; status: number; retryAfter: string | null }
  | { tipo: 'timeout' }
  | { tipo: 'rede' }

async function chamar(
  provedor: Provedor,
  corpo: Record<string, unknown>,
  timeoutMs: number,
  deps: Dependencias,
): Promise<RespostaHttp> {
  try {
    const resposta = await deps.fetch(provedor.url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(provedor.chave ? { Authorization: `Bearer ${provedor.chave}` } : {}),
        ...provedor.cabecalhos,
      },
      signal: AbortSignal.timeout(timeoutMs),
      body: JSON.stringify(corpo),
    })
    if (!resposta.ok) {
      await resposta.body?.cancel()
      return { tipo: 'http', status: resposta.status, retryAfter: resposta.headers.get('retry-after') }
    }
    const payload = await resposta.json()
    if (!payload || typeof payload !== 'object') return { tipo: 'http', status: 502, retryAfter: null }
    return { tipo: 'ok', payload: payload as Record<string, unknown> }
  } catch (erro) {
    const nome = erro instanceof Error ? erro.name : ''
    return nome === 'TimeoutError' || nome === 'AbortError' ? { tipo: 'timeout' } : { tipo: 'rede' }
  }
}

export async function executarCascata<T>(
  config: ConfiguracaoCascata,
  tarefa: Tarefa,
  validar: (valor: unknown) => T,
  deps: Dependencias = dependenciasPadrao,
): Promise<SucessoCascata<T> | FalhaCascata> {
  const inicio = deps.agora()
  const tentativas: Tentativa[] = []

  for (const provedor of config.provedores) {
    for (const modelo of provedor.modelos) {
      const alvo = `${provedor.id}:${modelo}`
      const agora = deps.agora()
      if (bloqueado(provedor.id, agora) || bloqueado(alvo, agora)) {
        tentativas.push({ alvo, resultado: 'pulado_bloqueio', ms: 0 })
        continue
      }
      const restante = config.orcamentoMs - (agora - inicio)
      if (restante < 2000) {
        registrar(tarefa.nome, tentativas, false)
        return { valor: null, tentativas }
      }

      const base: Record<string, unknown> = {
        model: modelo,
        temperature: 0.2,
        max_tokens: tarefa.maxTokens,
        messages: [
          { role: 'system', content: tarefa.sistema },
          { role: 'user', content: tarefa.usuario },
        ],
      }
      const opcionais: Record<string, unknown> = {
        ...(provedor.modoJson ? { response_format: { type: 'json_object' } } : {}),
        ...provedor.extras,
      }
      const temOpcionais = Object.keys(opcionais).length > 0 && !semParametrosOpcionais.has(alvo)
      const timeout = Math.min(config.timeoutMs, restante)

      let resposta = await chamar(provedor, temOpcionais ? { ...base, ...opcionais } : base, timeout, deps)
      // Alguns modelos gratuitos recusam response_format/reasoning_effort com
      // HTTP 400/422. Repete uma vez sem esses parâmetros e memoriza o ajuste.
      if (temOpcionais && resposta.tipo === 'http' && (resposta.status === 400 || resposta.status === 422)) {
        const restanteRetry = config.orcamentoMs - (deps.agora() - inicio)
        if (restanteRetry >= 2000) {
          resposta = await chamar(provedor, base, Math.min(config.timeoutMs, restanteRetry), deps)
          if (resposta.tipo === 'ok') semParametrosOpcionais.add(alvo)
        }
      }

      const ms = deps.agora() - agora
      const fim = deps.agora()

      if (resposta.tipo === 'timeout') {
        bloquear(alvo, 20_000, fim)
        tentativas.push({ alvo, resultado: 'timeout', ms })
        continue
      }
      if (resposta.tipo === 'rede') {
        bloquear(provedor.id, 20_000, fim)
        tentativas.push({ alvo, resultado: 'rede', ms })
        // Falha de rede atinge o provedor inteiro: não insiste nos outros modelos dele.
        break
      }
      if (resposta.tipo === 'http') {
        const { status } = resposta
        if (status === 429) {
          bloquear(alvo, lerRetryAfter(resposta.retryAfter, fim) ?? 60_000, fim)
          tentativas.push({ alvo, resultado: 'limite', status, ms })
          continue
        }
        if (status === 401 || status === 402 || status === 403) {
          // Chave recusada ou cota/saldo do provedor esgotado: pula o provedor todo.
          bloquear(provedor.id, 10 * 60_000, fim)
          tentativas.push({ alvo, resultado: 'autenticacao', status, ms })
          break
        }
        if (status === 404) {
          bloquear(alvo, 30 * 60_000, fim)
          tentativas.push({ alvo, resultado: 'modelo_indisponivel', status, ms })
          continue
        }
        if (status >= 500) {
          bloquear(alvo, 15_000, fim)
          tentativas.push({ alvo, resultado: 'erro_servidor', status, ms })
          continue
        }
        tentativas.push({ alvo, resultado: 'requisicao_invalida', status, ms })
        continue
      }

      const texto = textoDaResposta(resposta.payload)
      let bruto: unknown
      try {
        if (!texto) throw new Error('sem conteúdo')
        bruto = extrairJson(texto)
      } catch {
        tentativas.push({ alvo, resultado: 'resposta_invalida', ms })
        continue
      }

      let valor: T
      try {
        valor = validar(bruto)
      } catch (erro) {
        console.warn(`[ia] ${tarefa.nome}: ${alvo} fora do contrato: ${erro instanceof Error ? erro.message : erro}`)
        tentativas.push({ alvo, resultado: 'contrato_invalido', ms })
        continue
      }

      const uso = (resposta.payload.usage ?? {}) as Record<string, unknown>
      tentativas.push({ alvo, resultado: 'ok', ms })
      registrar(tarefa.nome, tentativas, true)
      return {
        valor,
        modelo: alvo.slice(0, 100),
        entrada: Math.max(0, Math.trunc(Number(uso.prompt_tokens ?? uso.input_tokens ?? 0) || 0)),
        saida: Math.max(0, Math.trunc(Number(uso.completion_tokens ?? uso.output_tokens ?? 0) || 0)),
        tentativas,
      }
    }
  }

  registrar(tarefa.nome, tentativas, false)
  return { valor: null, tentativas }
}

function registrar(tarefa: string, tentativas: Tentativa[], sucesso: boolean) {
  // Registra somente metadados; relatos e respostas nunca vão para o log.
  const trilha = tentativas
    .map((t) => `${t.alvo}=${t.resultado}${t.status ? `(${t.status})` : ''}${t.ms ? `/${t.ms}ms` : ''}`)
    .join(' → ')
  const mensagem = `[ia] ${tarefa}: ${sucesso ? 'atendida' : 'sem resposta remota'} | ${trilha || 'nenhum provedor configurado'}`
  if (sucesso) console.info(mensagem)
  else console.warn(mensagem)
}
