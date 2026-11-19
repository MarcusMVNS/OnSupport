// Testes da cascata sem rede: o fetch é simulado por provedor/modelo.
// Execute com: deno test supabase/functions/triagem-ti/

import {
  carregarConfiguracao,
  executarCascata,
  extrairJson,
  reiniciarEstadoCascata,
  type ConfiguracaoCascata,
} from './cascata.ts'
import {
  classificacaoLocal,
  normalizarClassificacao,
  assistenteLocal,
  normalizarAssistente,
  normalizarSugestoes,
  promptTriagem,
  sugestoesLocais,
} from './contratos.ts'

function igual(atual: unknown, esperado: unknown, mensagem = '') {
  const a = JSON.stringify(atual)
  const e = JSON.stringify(esperado)
  if (a !== e) throw new Error(`${mensagem}\n  atual:    ${a}\n  esperado: ${e}`)
}

function verdadeiro(condicao: unknown, mensagem: string) {
  if (!condicao) throw new Error(mensagem)
}

const TRIAGEM_VALIDA = {
  dentro_escopo: true,
  mensagem: 'Entendi: sua VPN não conecta desde hoje cedo.',
  categoria: 'Rede',
  titulo_sugerido: 'VPN corporativa sem conexão',
  palavras_chave: ['vpn', 'conexão'],
  resumo: 'Usuário não consegue conectar à VPN corporativa.',
  solucoes: ['Reinicie o cliente de VPN.', 'Teste a internet abrindo um site externo.'],
  area_tecnica: 'Redes e infraestrutura',
  complexidade: 'média',
  prioridade_sugerida: 'média',
  confianca: 85,
}

type Roteiro = Record<string, () => Response>

function resposta(conteudo: string, status = 200, headers: Record<string, string> = {}) {
  return new Response(
    JSON.stringify({ choices: [{ message: { content: conteudo } }], usage: { prompt_tokens: 10, completion_tokens: 5 } }),
    { status, headers },
  )
}

function simular(roteiro: Roteiro) {
  const chamadas: string[] = []
  const fetchFalso = ((_url: string | URL | Request, init?: RequestInit) => {
    const corpo = JSON.parse(String(init?.body))
    const alvo = String(corpo.model)
    chamadas.push(`${alvo}${corpo.response_format ? '+json' : ''}`)
    const passo = roteiro[alvo]
    if (!passo) return Promise.reject(new TypeError('rede indisponível'))
    return Promise.resolve(passo())
  }) as typeof fetch
  return { chamadas, deps: { fetch: fetchFalso, agora: () => Date.now() } }
}

function configuracao(): ConfiguracaoCascata {
  return carregarConfiguracao((nome) =>
    ({
      AI_PROVIDER_ORDER: 'groq,gemini,openrouter,mock',
      GROQ_API_KEY: 'g',
      GROQ_MODELS: 'g1,g2',
      GEMINI_API_KEY: 'm',
      GEMINI_MODELS: 'gem1',
      OPENROUTER_API_KEY: 'o',
      OPENROUTER_MODELS: 'pago/modelo,openrouter/free',
    })[nome]
  )
}

const tarefa = { nome: 'teste', sistema: 's', usuario: 'u', maxTokens: 100 }
const validar = (valor: unknown) => normalizarClassificacao(valor, 'vpn não conecta')

Deno.test('configuração ignora provedores sem chave e modelos pagos do OpenRouter', () => {
  const config = configuracao()
  igual(config.provedores.map((p) => p.id), ['groq', 'gemini', 'openrouter'])
  igual(config.provedores[2].modelos, ['openrouter/free'])
  igual(config.usarMock, true)
  igual(carregarConfiguracao(() => undefined).provedores, [], 'sem secrets nenhum provedor remoto')
})

Deno.test('cascata segue para o próximo provedor após 429, 401 e JSON fora do contrato', async () => {
  reiniciarEstadoCascata()
  const { chamadas, deps } = simular({
    g1: () => resposta('', 429, { 'retry-after': '30' }),
    g2: () => resposta('{"dentro_escopo": true, "titulo_sugerido": "x"}'),
    gem1: () => resposta('', 401),
    'openrouter/free': () => resposta('```json\n' + JSON.stringify(TRIAGEM_VALIDA) + '\n```'),
  })
  const resultado = await executarCascata(configuracao(), tarefa, validar, deps)
  verdadeiro(resultado.valor, 'deveria ter resposta')
  igual(resultado.valor && 'modelo' in resultado ? resultado.modelo : null, 'openrouter:openrouter/free')
  igual(chamadas, ['g1+json', 'g2+json', 'gem1+json', 'openrouter/free+json'])
  igual(resultado.valor?.categoria, 'rede', 'normaliza "Rede"')
  igual(resultado.valor?.complexidade, 'media', 'remove acento')
  igual(resultado.valor?.prioridade_sugerida, 'normal', 'média → normal')
  igual(resultado.valor?.confianca, 0.85, '85 → 0.85')
})

Deno.test('bloqueio temporário evita chamar de novo o provedor limitado ou com chave recusada', async () => {
  // Continua com o estado do teste anterior: g1 (429) e gemini (401) bloqueados.
  const { chamadas, deps } = simular({
    g2: () => resposta(JSON.stringify(TRIAGEM_VALIDA)),
  })
  const resultado = await executarCascata(configuracao(), tarefa, validar, deps)
  igual(chamadas, ['g2+json'])
  igual(resultado.tentativas.map((t) => t.resultado), ['pulado_bloqueio', 'ok'])
})

Deno.test('repete sem response_format quando o modelo recusa o parâmetro', async () => {
  reiniciarEstadoCascata()
  const { chamadas, deps } = simular({
    g1: () => resposta('', 400),
  })
  let tentativa = 0
  const deps2 = {
    ...deps,
    fetch: ((url: string | URL | Request, init?: RequestInit) => {
      const corpo = JSON.parse(String(init?.body))
      if (corpo.model === 'g1' && !corpo.response_format) {
        tentativa++
        chamadas.push('g1')
        return Promise.resolve(resposta(`Claro! Aqui está: ${JSON.stringify(TRIAGEM_VALIDA)}`))
      }
      return deps.fetch(url, init)
    }) as typeof fetch,
  }
  const resultado = await executarCascata(configuracao(), tarefa, validar, deps2)
  igual(chamadas, ['g1+json', 'g1'])
  igual(tentativa, 1)
  verdadeiro(resultado.valor, 'deveria aceitar a resposta sem modo JSON')
})

Deno.test('sem nenhum provedor disponível a cascata devolve null (o chamador usa o mock)', async () => {
  reiniciarEstadoCascata()
  const { deps } = simular({})
  const resultado = await executarCascata(configuracao(), tarefa, validar, deps)
  igual(resultado.valor, null)
  // Falha de rede pula os demais modelos do mesmo provedor.
  igual(resultado.tentativas.map((t) => t.alvo), ['groq:g1', 'gemini:gem1', 'openrouter:openrouter/free'])
})

Deno.test('extrairJson tolera <think>, cercas e texto ao redor', () => {
  igual(extrairJson('<think>hmm {a}</think>\n```json\n{"a":1}\n```'), { a: 1 })
  igual(extrairJson('Resposta: {"a":{"b":2}} fim'), { a: { b: 2 } })
})

Deno.test('normalização rejeita o essencial ausente e aceita fora do escopo', () => {
  igual(normalizarClassificacao({ dentro_escopo: false }, 'bolo').dentro_escopo, false)
  igual(normalizarClassificacao({ dentro_escopo: 'false' }, 'bolo').dentro_escopo, false)
  let rejeitou = false
  try {
    normalizarClassificacao({ ...TRIAGEM_VALIDA, solucoes: ['Reinicie o roteador.', 'Reinicie o roteador.'] }, 'x')
  } catch {
    rejeitou = true
  }
  verdadeiro(rejeitou, 'soluções repetidas devem ser rejeitadas')
  const extra = normalizarClassificacao({ ...TRIAGEM_VALIDA, solucoes: ['A primeira ação segura.', 'Outra coisa diferente.', 'Mais uma.'] }, 'x')
  igual(extra.solucoes.length, 2, 'corta para duas soluções')
})

Deno.test('fallback local respeita os limites do banco', () => {
  for (const relato of ['minha impressora não imprime', 'meu SAP trava ao faturar', 'algo estranho aconteceu']) {
    const local = classificacaoLocal(relato)
    verdadeiro(local.dentro_escopo && local.solucoes.length === 2, relato)
    verdadeiro(local.palavras_chave.length >= 1 && local.palavras_chave.length <= 5, relato)
    verdadeiro(local.resumo!.length <= 2000, relato)
  }
  igual(classificacaoLocal('meu SAP trava ao faturar').categoria, 'software')
})

Deno.test('sugestões locais nunca repetem lotes anteriores', () => {
  const primeiro = sugestoesLocais([])
  const segundo = sugestoesLocais(primeiro)
  verdadeiro(!segundo.some((item) => primeiro.includes(item)), 'segundo lote repetiu o primeiro')
  let rejeitou = false
  try {
    normalizarSugestoes({ sugestoes: [primeiro[0], primeiro[1]] }, primeiro)
  } catch {
    rejeitou = true
  }
  verdadeiro(rejeitou, 'deveria rejeitar sugestões repetidas')
})

Deno.test('aceita área própria da empresa pelo código ou pelo nome', () => {
  const areas = [{ codigo: 'emp_abc123', nome: 'ERP Protheus', descricao: 'Faturamento e estoque' }]
  const porCodigo = normalizarClassificacao({ ...TRIAGEM_VALIDA, categoria: 'emp_abc123' }, 'nota', areas)
  igual(porCodigo.categoria, 'emp_abc123')
  igual(porCodigo.area_tecnica, 'ERP Protheus')
  const porNome = normalizarClassificacao({ ...TRIAGEM_VALIDA, categoria: 'ERP Protheus' }, 'nota', areas)
  igual(porNome.categoria, 'emp_abc123')
  const desconhecida = normalizarClassificacao({ ...TRIAGEM_VALIDA, categoria: 'emp_outra' }, 'vpn', areas)
  igual(desconhecida.categoria, 'rede', 'código de outra empresa nunca é aceito')
  igual(classificacaoLocal('O ERP Protheus não fatura', areas).categoria, 'emp_abc123')
  verdadeiro(promptTriagem(areas).includes('"emp_abc123": ERP Protheus'), 'prompt lista a área')
})

Deno.test('assistente descarta passos já orientados e exige dois inéditos', () => {
  const anteriores = ['Reinicie o computador e tente reconectar a VPN.', 'Verifique se a internet está ativa.']
  const ok = normalizarAssistente({
    resposta: 'Vamos investigar o certificado do cliente VPN.',
    passos: ['Reinicie o computador e tente reconectar a VPN', 'Confira a validade do certificado do cliente VPN', 'Revise o log do serviço RasMan no Visualizador de Eventos'],
    confianca: 70,
  }, anteriores)
  igual(ok.passos.length, 2, 'removeu o passo repetido')
  igual(ok.confianca, 0.7)
  let rejeitou = false
  try {
    normalizarAssistente({ resposta: 'Tente de novo o mesmo.', passos: anteriores }, anteriores)
  } catch {
    rejeitou = true
  }
  verdadeiro(rejeitou, 'resposta só com passos repetidos deve ir para o próximo provedor')
  const local = assistenteLocal(anteriores)
  verdadeiro(local.passos.length >= 2, 'fallback local oferece passos inéditos')
})
