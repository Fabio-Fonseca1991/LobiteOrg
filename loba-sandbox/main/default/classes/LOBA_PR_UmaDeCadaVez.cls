/**
 * The rule for the Quotation Manager actions only the agent calls (Ler, Propor, Gravar, Guardar, Preparar, Criar,
 * Resumir reuniões): the agent sends one request at a time, so each takes the first request and gives the others this
 * answer, instead of failing on a platform limit when a Flow sends many. The actions a button or a Flow can call are
 * bulk-safe (LOBA_PR_PropostasEmMassaTest).
 * Clone of LOBA_UmaDeCadaVez (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_UmaDeCadaVez {
  public static final String ERROR = 'Uma de cada vez: esta ação trata um pedido por chamada.';
}
