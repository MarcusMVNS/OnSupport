// Diagnóstico local dos provedores gratuitos (não é publicado como rota).
// Testa cada provedor configurado isoladamente e depois a cascata completa,
// usando as mesmas variáveis dos Secrets da Edge Function.
//
//   deno run --allow-net --allow-env --env-file=supabase/functions/.env \
//     supabase/functions/triagem-ti/diagnostico.ts "Minha VPN não conecta desde hoje"

import { carregarConfiguracao, executarCascata, reiniciarEstadoCascata } from './cascata.ts'
import { mensagemUsuarioTriagem, normalizarClassificacao, PROMPT_TRIAGEM } from './contratos.ts'

const relato = Deno.args.join(' ').trim() || 'Minha VPN não conecta desde hoje cedo e preciso acessar o ERP.'
const config = carregarConfiguracao()
const tarefa = { nome: 'diagnostico', sistema: PROMPT_TRIAGEM, usuario: mensagemUsuarioTriagem(relato), maxTokens: 1200 }
const validar = (valor: unknown) => normalizarClassificacao(valor, relato)

if (!config.provedores.length) {
  console.log('Nenhum provedor configurado. Defina ao menos uma chave (ex.: GROQ_API_KEY) no arquivo .env.')
  Deno.exit(1)
}

console.log(`Relato: ${relato}\n`)
for (const provedor of config.provedores) {
  reiniciarEstadoCascata()
  const inicio = Date.now()
  const resultado = await executarCascata({ ...config, provedores: [provedor] }, tarefa, validar)
  const status = resultado.valor ? `OK em ${Date.now() - inicio} ms` : 'FALHOU'
  console.log(`\n=== ${provedor.id}: ${status}`)
  if (resultado.valor && 'modelo' in resultado) {
    console.log(`  modelo: ${resultado.modelo}`)
    console.log(`  categoria: ${resultado.valor.categoria} | título: ${resultado.valor.titulo_sugerido}`)
    console.log(`  mensagem: ${resultado.valor.mensagem}`)
    resultado.valor.solucoes.forEach((solucao, i) => console.log(`  solução ${i + 1}: ${solucao}`))
  }
}

reiniciarEstadoCascata()
const completo = await executarCascata(config, tarefa, validar)
console.log(`\n=== Cascata completa: ${completo.valor && 'modelo' in completo ? completo.modelo : 'sem resposta (o mock local seria usado)'}`)
