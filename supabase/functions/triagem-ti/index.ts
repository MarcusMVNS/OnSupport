import { withSupabase } from 'npm:@supabase/server@^1'

import { carregarConfiguracao, executarCascata } from './cascata.ts'
import {
  analiseLocal,
  assistenteLocal,
  mensagemUsuarioAssistente,
  normalizarAssistente,
  orientacoesAnteriores,
  PROMPT_ASSISTENTE,
  classificacaoLocal,
  mensagemUsuarioContexto,
  mensagemUsuarioTriagem,
  normalizarAnalise,
  normalizarClassificacao,
  normalizarSugestoes,
  PROMPT_ANALISE,
  PROMPT_SUGESTOES,
  promptTriagem,
  sugestoesExistentes,
  sugestoesLocais,
  type AreaEmpresa,
  type Classificacao,
  type Diagnostico,
} from './contratos.ts'

const MODELO_LOCAL = 'mock-local'

type Origem = { modelo: string; entrada: number; saida: number }
const ORIGEM_LOCAL: Origem = { modelo: MODELO_LOCAL, entrada: 0, saida: 0 }

// deno-lint-ignore no-explicit-any
type ClienteSupabase = any

function erro(mensagem: string, status: number, codigo: string) {
  return Response.json({ erro: mensagem, codigo }, { status })
}

function iaIndisponivel() {
  return erro(
    'Nenhum serviço de IA gratuito respondeu agora. Tente novamente em instantes.',
    503,
    'ia_indisponivel',
  )
}

async function registrarClassificacao(
  admin: ClienteSupabase,
  triagemId: string,
  resultado: Classificacao,
  origem: Origem,
) {
  const principal = await admin.rpc('registrar_resultado_triagem_ia', {
    triagem_alvo_id: triagemId,
    dentro_escopo: resultado.dentro_escopo,
    nova_categoria: resultado.categoria,
    novo_titulo: resultado.titulo_sugerido,
    novas_palavras_chave: resultado.palavras_chave,
    novo_resumo: resultado.resumo,
    novas_solucoes: resultado.solucoes,
    modelo_utilizado: origem.modelo,
    quantidade_tokens_entrada: origem.entrada,
    quantidade_tokens_saida: origem.saida,
  })
  if (principal.error) throw new Error(`registrar_resultado_triagem_ia: ${principal.error.message}`)
  if (!resultado.dentro_escopo) return

  // Metadados complementares (migração 202611080001). Não bloqueiam a triagem:
  // se a migração ainda não foi aplicada, o usuário continua atendido.
  const extra = await admin.rpc('registrar_classificacao_triagem_ia', {
    triagem_alvo_id: triagemId,
    nova_area_tecnica: resultado.area_tecnica,
    nova_complexidade: resultado.complexidade,
    nova_prioridade: resultado.prioridade_sugerida,
    nova_confianca: resultado.confianca,
    novas_causas: resultado.causas,
    novas_evidencias: resultado.evidencias,
    novas_informacoes_pendentes: resultado.informacoes_pendentes,
    deve_encaminhar: resultado.encaminhar_especialista,
    nova_especialidade: resultado.especialidade_recomendada,
  })
  if (extra.error) console.warn('[ia] Classificação complementar não registrada:', extra.error.message)
}

/** Áreas ativas criadas pela empresa do usuário (a RLS limita à própria empresa). */
async function areasDaEmpresa(cliente: ClienteSupabase): Promise<AreaEmpresa[]> {
  const { data, error } = await cliente
    .from('areas_suporte')
    .select('codigo, nome, descricao')
    .not('empresa_id', 'is', null)
    .eq('ativo', true)
    .order('ordem')
  if (error) {
    console.warn('[ia] Áreas da empresa indisponíveis:', error.message)
    return []
  }
  return (Array.isArray(data) ? data : []).filter(
    (area): area is AreaEmpresa => typeof area?.codigo === 'string' && typeof area?.nome === 'string',
  )
}

async function triar(req: Record<string, unknown>, ctx: { supabase: ClienteSupabase; supabaseAdmin: ClienteSupabase }) {
  const relato = typeof req.relato === 'string' ? req.relato.trim() : ''
  if (relato.length < 3 || relato.length > 4000) {
    return erro('O relato deve ter entre 3 e 4000 caracteres.', 400, 'relato_invalido')
  }

  const config = carregarConfiguracao()
  const iniciada = await ctx.supabase.rpc('iniciar_triagem', { novo_relato: relato })
  if (iniciada.error || typeof iniciada.data !== 'string') {
    const limite = iniciada.error?.code === '54000'
    return erro(
      iniciada.error?.message ?? 'Não foi possível iniciar a triagem.',
      limite ? 429 : 400,
      limite ? 'limite_triagem' : 'inicio_triagem',
    )
  }
  const triagemId: string = iniciada.data

  const marcarErro = async () => {
    const { error } = await ctx.supabaseAdmin
      .from('triagens_ia')
      .update({ resultado: 'erro', processado_em: new Date().toISOString() })
      .eq('id', triagemId)
    if (error) console.error('[ia] Falha ao marcar triagem com erro:', error.message)
  }

  try {
    const areas = await areasDaEmpresa(ctx.supabase)
    const remoto = await executarCascata(
      config,
      { nome: 'triagem', sistema: promptTriagem(areas), usuario: mensagemUsuarioTriagem(relato), maxTokens: 1200 },
      (valor) => normalizarClassificacao(valor, relato, areas),
    )

    let resultado: Classificacao
    let origem: Origem
    if (remoto.valor) {
      resultado = remoto.valor
      origem = remoto
    } else if (config.usarMock) {
      resultado = classificacaoLocal(relato, areas)
      origem = ORIGEM_LOCAL
    } else {
      await marcarErro()
      return iaIndisponivel()
    }

    await registrarClassificacao(ctx.supabaseAdmin, triagemId, resultado, origem)

    if (!resultado.dentro_escopo) {
      return Response.json({
        triagem_id: triagemId,
        dentro_escopo: false,
        mensagem: 'Este assistente atende somente assuntos de TI.',
      })
    }
    // Sem IA, a classificação local só serve para registrar o chamado: o app
    // avisa o usuário e envia direto para a fila, sem mostrar as soluções
    // genéricas como se fossem uma análise.
    const iaDisponivel = origem.modelo !== MODELO_LOCAL
    return Response.json({
      triagem_id: triagemId,
      dentro_escopo: true,
      ia_disponivel: iaDisponivel,
      mensagem: iaDisponivel
        ? resultado.mensagem ?? 'Tente estas duas verificações antes de abrir o chamado.'
        : 'Nenhuma IA está disponível no momento. Seu relato será enviado direto para a equipe de suporte.',
      categoria: resultado.categoria,
      titulo: resultado.titulo_sugerido,
      palavras_chave: resultado.palavras_chave,
      resumo: resultado.resumo,
      solucoes: resultado.solucoes,
      area_tecnica: resultado.area_tecnica,
      complexidade: resultado.complexidade,
      prioridade_sugerida: resultado.prioridade_sugerida,
      confianca: resultado.confianca,
    })
  } catch (falha) {
    console.error('[ia] Falha na triagem:', falha instanceof Error ? falha.message : falha)
    await marcarErro()
    return erro('Não foi possível concluir a triagem.', 502, 'triagem_indisponivel')
  }
}

async function apoiarTecnico(
  acao: 'sugerir_solucoes' | 'analisar_chamado',
  req: Record<string, unknown>,
  ctx: { supabase: ClienteSupabase; supabaseAdmin: ClienteSupabase },
  usuarioId: string,
) {
  const chamadoId = typeof req.chamado_id === 'string' ? req.chamado_id.trim() : ''
  if (!/^[0-9a-f-]{36}$/i.test(chamadoId)) {
    return erro('Identificador do chamado inválido.', 400, 'chamado_invalido')
  }

  const analise = acao === 'analisar_chamado'
  const preparado = await ctx.supabase.rpc(
    analise ? 'preparar_contexto_analise_ia' : 'preparar_contexto_sugestoes_ia',
    { chamado_alvo_id: chamadoId },
  )
  if (preparado.error || !preparado.data || typeof preparado.data !== 'object' || Array.isArray(preparado.data)) {
    const limite = preparado.error?.code === '54000'
    return erro(
      preparado.error?.message ?? 'Chamado indisponível para a IA.',
      limite ? 429 : 403,
      limite ? 'limite_ia' : 'contexto_ia',
    )
  }

  const contexto = preparado.data as Record<string, unknown>
  const config = carregarConfiguracao()

  try {
    if (analise) {
      const remoto = await executarCascata(
        config,
        { nome: 'analise', sistema: PROMPT_ANALISE, usuario: mensagemUsuarioContexto(contexto), maxTokens: 1600 },
        normalizarAnalise,
      )
      if (!remoto.valor && !config.usarMock) return iaIndisponivel()
      const resultado: Diagnostico = remoto.valor ?? analiseLocal(contexto)
      const origem: Origem = remoto.valor ? remoto : ORIGEM_LOCAL

      const salvo = await ctx.supabaseAdmin.rpc('registrar_analise_ia_chamado', {
        chamado_alvo_id: chamadoId,
        solicitante_id: usuarioId,
        novo_resumo: resultado.resumo_tecnico,
        novas_causas: resultado.causas,
        novas_evidencias: resultado.evidencias,
        novos_procedimentos: resultado.procedimentos,
        novas_solucoes: resultado.solucoes,
        deve_encaminhar: resultado.encaminhar_especialista,
        nova_especialidade: resultado.especialidade_recomendada,
        nova_confianca: resultado.confianca,
        modelo_utilizado: origem.modelo,
        quantidade_tokens_entrada: origem.entrada,
        quantidade_tokens_saida: origem.saida,
      })
      if (salvo.error) throw new Error(`registrar_analise_ia_chamado: ${salvo.error.message}`)
      return Response.json({ analise_id: salvo.data, analise: resultado })
    }

    const existentes = sugestoesExistentes(contexto)
    const remoto = await executarCascata(
      config,
      { nome: 'sugestoes', sistema: PROMPT_SUGESTOES, usuario: mensagemUsuarioContexto(contexto), maxTokens: 700 },
      (valor) => normalizarSugestoes(valor, existentes),
    )
    if (!remoto.valor && !config.usarMock) return iaIndisponivel()
    const sugestoes = remoto.valor ?? sugestoesLocais(existentes)
    const origem: Origem = remoto.valor ? remoto : ORIGEM_LOCAL

    const salvo = await ctx.supabaseAdmin.rpc('registrar_sugestoes_ia_chamado', {
      chamado_alvo_id: chamadoId,
      solicitante_id: usuarioId,
      novas_sugestoes: sugestoes,
      modelo_utilizado: origem.modelo,
      quantidade_tokens_entrada: origem.entrada,
      quantidade_tokens_saida: origem.saida,
    })
    if (salvo.error) throw new Error(`registrar_sugestoes_ia_chamado: ${salvo.error.message}`)
    return Response.json({ chamado_id: chamadoId, lote_id: salvo.data, sugestoes })
  } catch (falha) {
    console.error(`[ia] Falha em ${acao}:`, falha instanceof Error ? falha.message : falha)
    return erro(
      analise ? 'Não foi possível concluir a análise agora.' : 'Não foi possível gerar duas sugestões inéditas.',
      502,
      analise ? 'analise_indisponivel' : 'sugestoes_internas',
    )
  }
}

/** Conversa do analista com a IA dentro do chamado (uso interno da equipe). */
async function assistente(
  req: Record<string, unknown>,
  ctx: { supabase: ClienteSupabase; supabaseAdmin: ClienteSupabase },
  usuarioId: string,
) {
  const chamadoId = typeof req.chamado_id === 'string' ? req.chamado_id.trim() : ''
  if (!/^[0-9a-f-]{36}$/i.test(chamadoId)) {
    return erro('Identificador do chamado inválido.', 400, 'chamado_invalido')
  }
  const pergunta = typeof req.pergunta === 'string' ? req.pergunta.trim() : ''
  if (pergunta.length < 3 || pergunta.length > 2000) {
    return erro('A mensagem deve ter entre 3 e 2000 caracteres.', 400, 'pergunta_invalida')
  }

  const preparado = await ctx.supabase.rpc('preparar_contexto_assistente_ia', { chamado_alvo_id: chamadoId })
  if (preparado.error || !preparado.data || typeof preparado.data !== 'object' || Array.isArray(preparado.data)) {
    const limite = preparado.error?.code === '54000'
    return erro(
      preparado.error?.message ?? 'Chamado indisponível para o assistente.',
      limite ? 429 : 403,
      limite ? 'limite_ia' : 'contexto_ia',
    )
  }

  const contexto = preparado.data as Record<string, unknown>
  const anteriores = orientacoesAnteriores(contexto)
  const config = carregarConfiguracao()
  try {
    const remoto = await executarCascata(
      config,
      {
        nome: 'assistente',
        sistema: PROMPT_ASSISTENTE,
        usuario: mensagemUsuarioAssistente(contexto, pergunta),
        maxTokens: 1400,
      },
      (valor) => normalizarAssistente(valor, anteriores),
    )
    if (!remoto.valor && !config.usarMock) return iaIndisponivel()
    const resultado = remoto.valor ?? assistenteLocal(anteriores)
    const origem: Origem = remoto.valor ? remoto : ORIGEM_LOCAL

    const salvo = await ctx.supabaseAdmin.rpc('registrar_resposta_assistente_ia', {
      chamado_alvo_id: chamadoId,
      solicitante_id: usuarioId,
      nova_pergunta: pergunta,
      nova_resposta: resultado.resposta,
      nova_hipotese: resultado.hipotese,
      novos_passos: resultado.passos,
      nova_verificacao: resultado.verificacao,
      deve_encaminhar: resultado.encaminhar_especialista,
      nova_especialidade: resultado.especialidade_recomendada,
      nova_confianca: resultado.confianca,
      modelo_utilizado: origem.modelo,
      quantidade_tokens_entrada: origem.entrada,
      quantidade_tokens_saida: origem.saida,
    })
    if (salvo.error) throw new Error(`registrar_resposta_assistente_ia: ${salvo.error.message}`)
    return Response.json({ id: salvo.data, ...resultado })
  } catch (falha) {
    console.error('[ia] Falha no assistente:', falha instanceof Error ? falha.message : falha)
    return erro('O assistente não conseguiu propor uma nova solução agora.', 502, 'assistente_indisponivel')
  }
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (req, ctx) => {
    if (req.method !== 'POST') return erro('Método não permitido.', 405, 'metodo_invalido')

    let corpo: Record<string, unknown>
    try {
      const lido = await req.json()
      if (!lido || typeof lido !== 'object' || Array.isArray(lido)) throw new Error()
      corpo = lido as Record<string, unknown>
    } catch {
      return erro('Envie um corpo JSON válido.', 400, 'json_invalido')
    }

    if (corpo.acao === 'sugerir_solucoes' || corpo.acao === 'analisar_chamado') {
      const usuarioId = String(ctx.userClaims?.id ?? ctx.jwtClaims?.sub ?? '')
      return apoiarTecnico(corpo.acao, corpo, ctx, usuarioId)
    }
    if (corpo.acao === 'assistente_chamado') {
      return assistente(corpo, ctx, String(ctx.userClaims?.id ?? ctx.jwtClaims?.sub ?? ''))
    }
    return triar(corpo, ctx)
  }),
}
