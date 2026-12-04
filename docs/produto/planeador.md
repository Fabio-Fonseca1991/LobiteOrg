# The week planner: contract

**Read it to:** build the week planner of the package (stages 1 to 4 below), and later to configure it in a client's org. It is the contract the builders work to: class names, exact public signatures, the settings, the custom metadata type, the filter grammar, the JSON, the behaviour as rules a test can check, and who owns which file.

**Status:** designed on 2026-11-29 from Part B of the plan of 2026-11-27 and the reviewed design (the design wins where they differ). **Built on 2026-12-02** (stages 1 to 4, in version 0.4.0 of the package, not released yet) and green in the scratch orgs `pacoteTeste2` and `pacoteTeste3`; the places where the build differs from this text are brought into line below and listed under «Deviations». **Cut from 0.4.0:** the extension point (`LOBA_AC_FontePlanoExtensao`, `LOBA_AC_FontePlanoContexto`; a row with `LOBA_Classe__c` filled is invalid), the `{Key}` token in filters, and prospects. **Not yet proven in a client org:** the agent blocks (`modelos/blocos/planeador.md`) passed the lint only. The planner ships **dormant**: the switch `Capacidade_Planeador` is off unless the client's settings say otherwise. For a client's administrator: `configuracao.md`, «The week planner»; migration step 7.7 of `guia-migracao-passo-a-passo.md`.

**The rule behind it (Fábio, 2026-11-27): «as dynamic as possible so it adapts to any project».** Everything client-specific is a setting (a `LOBA_Config_Org__mdt` key with a default in code, read through `LOBA_AC_Config`) or a row of `LOBA_Fonte_Plano__mdt`. No client name, field, stage or word appears in package code, labels or tests. Tests use standard objects and fields only (Opportunity, Lead, Quote, Event, Task, Account, Contact) and set rows through `LOBA_AC_FontePlano.recordsOverride`.

Source being ported (read only, never edited): Lobite's planner in `LobiteOrg-apagar/force-app/main/default/classes/`: `LOBA_PlaneadorSemana`, `LOBA_PlanearSemana`, `LOBA_PlanoSemana*`, `LOBA_AgendarSemana`, `LOBA_AnularPlano` and their tests. Lobite keeps its own planner; the package version is the generic one.

## 1. What the rep sees (agent-facing shape, as Lobite's)

1. «Organiza a minha semana» / «planeia a próxima semana» → the action **LOBA AC Planear semana**: a numbered plan by day (visits with their time, then calls, messages and tasks), the holidays, what was left out, and the reminders already in the calendar under «Já marcado». Nothing is saved.
2. «Tira a 3 e a 7» → the same action with `remover` and the previous plan: the items go out, the rest is numbered again from 1.
3. After his yes → **LOBA AC Agendar semana** creates the events and tasks (tagged with the ISO week) and returns the hidden list `itens`, numbered as the plan he read, so «apaga a 3» works at once through `LOBA_AC_ApagarAtividade`.
4. «Anula o plano» → **LOBA AC Anular plano** with `confirmar` false: says what would go and returns a token; after a bare «sim» the script calls it with `confirmar` true and the token.

The agent's gates (which turn, which yes) are the script's business and are not in this contract; a client script calls the three actions the way Lobite's agent does.

## 2. Classes

All classes are `with sharing`, read and write in user mode, run no query inside a loop, are at most 500 lines (a builder who goes over splits a helper in his own stage, named `LOBA_AC_Plano*` or `LOBA_AC_Planeador*`), and take every sentence from Custom Labels (section 9). `String` outputs are never null (`''` when empty). Days and hours are always in `LOBA_AC_DataHora.zone()` (the key `Fuso_Horario`, else the user's time zone): «today» is `LOBA_AC_DataHora.localDay(Datetime.now())`, an hour is made with `LOBA_AC_DataHora.inZone(day, time)` and read with `localTime(moment)`.

| Class                                                                                                 | Stage | Job                                                                                                              |
| ----------------------------------------------------------------------------------------------------- | ----- | ---------------------------------------------------------------------------------------------------------------- |
| `LOBA_AC_Config` (exists)                                                                             | 1     | Gains the planner key constants and their defaults (section 3)                                                   |
| `LOBA_AC_PlanoConfig` (new)                                                                           | 1     | Typed, validated readers of the planner keys; `problems()`                                                       |
| `LOBA_AC_PlanoJanela` (new)                                                                           | 1     | The week window of a request (shared by the loader, the planner and the invocable)                               |
| `LOBA_AC_FontePlano` (new)                                                                            | 1     | One source row, parsed from `LOBA_Fonte_Plano__mdt`; the test override                                           |
| `LOBA_Fonte_Plano__mdt` (new object)                                                                  | 1     | The sources, one row each, shipped empty (section 4)                                                             |
| `LOBA_AC_FiltroPlano` (new)                                                                           | 2a    | Filter grammar to checked SOQL with binds; `{path}` templates; place paths; row problems                         |
| `LOBA_AC_PlanoCondicao`, `LOBA_AC_PlanoCaminho`, `LOBA_AC_PlanoValor` (new, helpers of `FiltroPlano`) | 2a    | One filter condition to SOQL; a path checked against describe; a value read and rendered by its type             |
| `LOBA_AC_PlanoFontes` (new)                                                                           | 2a    | Runs each active row in user mode and turns records into candidates; «no next step»; de-duplication              |
| `LOBA_AC_PlanoSemana` (exists)                                                                        | 2b    | The plan model; the new `Item`; the new types                                                                    |
| `LOBA_AC_PlanoFactos` (new)                                                                           | 2b    | Everything else the planner reads: holidays, busy periods, decision-makers and channels, records already planned |
| `LOBA_AC_PlaneadorSemana` (ported), `LOBA_AC_PlaneadorDia` (new helper)                               | 2b    | Pure placement logic; the visits of one day                                                                      |
| `LOBA_AC_PlanearSemana` (ported)                                                                      | 3     | Invocable **LOBA AC Planear semana**                                                                             |
| `LOBA_AC_PlanoSemanaTexto` (new)                                                                      | 3     | The plan as text                                                                                                 |
| `LOBA_AC_PlanoSelector` (new)                                                                         | 3     | The plan-tagged event and task queries the schedule and the cancel need                                          |
| `LOBA_AC_AgendarSemana` (ported)                                                                      | 3     | Invocable **LOBA AC Agendar semana**                                                                             |
| `LOBA_AC_AnularPlano` (ported)                                                                        | 3     | Invocable **LOBA AC Anular plano**                                                                               |
| `LOBA_PR_Pedido` (exists)                                                                             | 3     | Gains the kind `ANULAR_PLANO`                                                                                    |
| `LOBA_AC_VerificarPlano` (new)                                                                        | 4     | The planner's semantic self-check lines                                                                          |
| `LOBA_AC_FontePlanoExtensao` + `LOBA_AC_FontePlanoContexto` (optional)                                | last  | Extension point. **Not built in 0.4.0**                                                                          |

### 2.1 Stage 1

```apex
public with sharing class LOBA_AC_PlanoConfig {
  /** Capacidade_Planeador is on. Blank, absent or any other word: off. */
  public static Boolean enabled();
  /** ISO weekdays worked (1 Monday ... 7 Sunday), ascending, no repeats; invalid or empty value gives 1..5. */
  public static List<Integer> workDays();
  /** From this ISO weekday on an empty request plans next week; 1..8 (8 = never); invalid gives 5. */
  public static Integer nextWeekFromDay();
  /** Visit start times "HH:mm" (zone()), valid, ascending, no repeats, at most 10; invalid or empty gives the default four. */
  public static List<String> visitSlots();
  /** Minutes per visit, 1..480; invalid gives 60. */
  public static Integer visitMinutes();
  /** Visits per day (normal), 1..10; invalid gives 3. */
  public static Integer visitsPerDay();
  /** Visits per day (maximum), never below visitsPerDay; invalid gives max(4, visitsPerDay). */
  public static Integer visitsPerDayMax();
  /** Tasks per day, 1..50; invalid gives 6. */
  public static Integer tasksPerDay();
  /** Plano_Um_Local_Por_Dia: a day holds the visits of one place only (isOn). */
  public static Boolean onePlacePerDay();
  /** Plano_Local split on "|": the default place paths, first non-blank wins. Never empty (default Account.BillingCity). */
  public static List<String> placePaths();
  /** Plano_Sem_Visita (";" list) as LOBA_AC_Pesquisa.plain texts: places whose visits become calls. */
  public static Set<String> noVisitPlaces();
  /** Plano_Km_Max, positive; invalid gives 50. */
  public static Decimal maxKm();
  /** Contact field with the preferred channel (Plano_Campo_Canal). */
  public static String channelField();
  /** Channel API value that means a visit (Plano_Canal_Visita). */
  public static String channelVisit();
  /** Channel API value that means a message (Plano_Canal_Mensagem). */
  public static String channelMessage();
  /** Plano_Saltar_Ja_Marcados (isOn). */
  public static Boolean skipAlreadyPlanned();
  /**
   * Syntactic problems of the planner keys, one pt-PT sentence each, every line starting with «Chave: » (the
   * convention of LOBA_AC_VerificarConfig.keep). A blank key is never a problem; a value that cannot be read is.
   */
  public static List<String> problems();
}
```

```apex
/** The days a request plans. Pure data plus one factory; no queries. */
public with sharing class LOBA_AC_PlanoJanela {
  /** Monday of the plan's week; also the filter token INICIO. */
  public Date segunda;
  /** Sunday of the plan's week: the last day a dated item may fall on. */
  public Date domingo;
  /** Last configured working day of the week (Monday + max(workDays) - 1); also the filter token FIM. */
  public Date fim;
  /** First day that can still be planned: the later of segunda and hoje. */
  public Date primeiroDia;
  /** Today in zone(); also the filter token HOJE. */
  public Date hoje;
  /** Now. */
  public Datetime agora;
  /** pt-PT sentence when the week is over (fim < hoje); null when the window is usable. */
  public String erro;

  /**
   * The window of a request (Lobite's weekOf, with the cutover from a key).
   * @param pedido A day of the week the rep asked for, already parsed; null for none
   * @param proximaSemana True for next week when no day is given
   * @param hoje Today in zone()
   * @param agora Now
   * @return The window; erro filled when the week is over
   */
  public static LOBA_AC_PlanoJanela de(
    Date pedido,
    Boolean proximaSemana,
    Date hoje,
    Datetime agora
  );
}
```

```apex
/** One source row. Fields mirror LOBA_Fonte_Plano__mdt (section 4). */
public with sharing class LOBA_AC_FontePlano {
  public static final String VISITA = 'Visita';
  public static final String CHAMADA = 'Chamada';
  public static final String MENSAGEM = 'Mensagem';
  public static final String TAREFA = 'Tarefa';
  public static final String LEMBRETE = 'Lembrete';
  public static final String AUTO = 'Auto';
  /** At most this many active rows are read; the rest are ignored and the self-check says so. */
  public static final Integer MAX_ACTIVE = 20;

  public String id; // DeveloperName: the Item's fonte
  public String nome; // MasterLabel
  public Boolean ativa;
  public Integer ordem; // null counts as 999999
  public String objeto;
  public String filtro;
  public String campoData;
  public Integer desvioDias; // null counts as 0
  public Integer diaAlvo;
  public String acao; // one of the constants above
  public String ligacao;
  public String local;
  public String assunto;
  public String motivo;
  public Boolean semProximoPasso;
  public Boolean prioridadeAlta;
  public String classe;

  /** The row of a metadata record. */
  public static LOBA_AC_FontePlano de(LOBA_Fonte_Plano__mdt registo);
  /** Every row, active or not, ordered by ordem then id (the override when a test set one). */
  public static List<LOBA_AC_FontePlano> todas();
  /** The active rows, ordered by ordem then id, at most MAX_ACTIVE. */
  public static List<LOBA_AC_FontePlano> ativas();
  /** Test only: the rows a test dictates (a test cannot create custom metadata). Null reads the org. */
  @TestVisible
  private static List<LOBA_AC_FontePlano> recordsOverride;
}
```

### 2.2 Stage 2a

```apex
public with sharing class LOBA_AC_FiltroPlano {
  /** A row compiled: either soql + binds, or erro. */
  public class Consulta {
    public Boolean valida;
    /** pt-PT reason when not valida (the first problem). */
    public String erro;
    /** Complete SOQL with binds and LIMIT 200. */
    public String soql;
    public Map<String, Object> binds;
    /** Paths selected beyond Id and OwnerId, exactly as the row and its templates name them. */
    public List<String> caminhos;
  }

  /** Compiles a row for one window: checks the object, every path and every value against describe. */
  public static Consulta compilar(
    LOBA_AC_FontePlano fonte,
    LOBA_AC_PlanoJanela janela,
    Id eu
  );
  /** The problems of a row, one pt-PT sentence each, each starting «Fonte_<id>: » (empty when the row is sound). */
  public static List<String> problemas(LOBA_AC_FontePlano fonte);
  /** Fills a template: {a|b:3} placeholders replaced from the record (section 5.3). Max 255 characters; trimmed. */
  public static String preencher(String modelo, SObject registo);
  /** The place of a record: the first non-blank path of «a|b:N», cut to N characters. '' when none. */
  public static String local(SObject registo, String caminhos);
  /** The paths the object's coordinates are read from (Account: BillingLatitude/Longitude; Lead: Latitude/Longitude;
   *  any other object with an Account relationship: Account.BillingLatitude/Longitude, never its own billing address); empty list when none is readable. */
  public static List<String> caminhosGeo(String objeto);
  /** The path of the linked record's name: «<ligacao>.Name» when readable, else null. */
  public static String caminhoNome(String objeto, String ligacao);
  /** The row's Local, else the default place paths (Plano_Local) the object can read; '' when none. */
  public static String expressaoLocal(LOBA_AC_FontePlano fonte);
}
```

```apex
public with sharing class LOBA_AC_PlanoFontes {
  /** What the active rows gave for one window. */
  public class Resultado {
    /** Items to place (acao Visita, Chamada, Mensagem, Tarefa or Auto still unresolved); dia null or dated. */
    public List<LOBA_AC_PlanoSemana.Item> candidatos = new List<LOBA_AC_PlanoSemana.Item>();
    /** Reminders (acao Lembrete), dated, never numbered. */
    public List<LOBA_AC_PlanoSemana.Item> lembretes = new List<LOBA_AC_PlanoSemana.Item>();
    /** Ids of Event and Task records read by a row whose action is not Lembrete (not counted as «already planned»). */
    public Set<Id> registosFonte = new Set<Id>();
    /** Rows skipped and why, for the self-check and logs; never shown to the rep. */
    public List<String> avisos = new List<String>();
  }

  /** Runs every active row for the running user and window; one query per row, plus two for «sem próximo passo». */
  public static Resultado carregar(LOBA_AC_PlanoJanela janela);
}
```

### 2.3 Stage 2b

```apex
public with sharing class LOBA_AC_PlanoSemana {
  // types: what the item finally is in the plan (replace the old four constants)
  public static final String TYPE_VISIT = 'Visita'; // becomes an Event
  public static final String TYPE_CALL = 'Ligar'; // becomes a Task, subtype Call
  public static final String TYPE_MESSAGE = 'Mensagem'; // becomes a Task
  public static final String TYPE_TASK = 'Tarefa'; // becomes a Task
  public static final String TYPE_REMINDER = 'Lembrete'; // shown, never created
  public String semana; // ISO week
  public Date inicio; // first day planned
  public Date fim; // last configured working day of the week
  public Date geradoEm; // today when built
  public List<Item> itens; // numbered; never a reminder
  public List<Item> lembretes; // reminders of the week, not numbered
  public List<Feriado> feriados;
  public List<String> jaMarcadas; // names left out because something is already in the week
  public List<String> naoCabem; // names that did not fit
  public class Item /* section 6.1 */ {
    public Boolean isVisit();
    public Boolean isReminder();
    public Item copy(); // the planner never changes its input
  }
  public class Feriado {
    public Date dia;
    public String nome;
  }
  public static LOBA_AC_PlanoSemana fromJson(String json);
  public String toJson();
  public Integer visits(); // tipo Visita
  public Integer tasks(); // every other numbered item
  public List<Integer> unknownNumbers(Set<Integer> numbers);
  public void remove(Set<Integer> numbers);
  public void renumber();
  public static String isoWeek(Date day);
  public static Date mondayOfIsoWeek(String isoWeek);
  public static Date mondayOf(Date day);
  public static Integer weekdayIndex(Date day);
}
```

The last four statics and `remove/renumber/unknownNumbers/fromJson/toJson` keep their current behaviour (other classes call them). `inicio` and `fim` keep their names; `fim` is no longer «Friday» but the last configured working day.

```apex
public with sharing class LOBA_AC_PlanoFactos {
  /** A busy period of the user (an event: not all-day, ShowAs not Free). */
  public class Ocupado {
    public Datetime inicio;
    public Datetime fim; /* also a constructor (inicio, fim) */
  }

  /** Everything the planner needs; built by hand in the planner's tests. */
  public class Entrada {
    public LOBA_AC_PlanoJanela janela;
    public List<LOBA_AC_PlanoSemana.Item> candidatos = new List<LOBA_AC_PlanoSemana.Item>(); // acao resolved (never Auto)
    public List<LOBA_AC_PlanoSemana.Item> lembretes = new List<LOBA_AC_PlanoSemana.Item>();
    public List<Ocupado> ocupados = new List<Ocupado>();
    /** Holidays between janela.primeiroDia and janela.domingo (LOBA_AC_Feriados.holidays). */
    public Map<Date, String> feriados = new Map<Date, String>();
    /** Ids (whatId, whoId, contaId) that already have an open task or a meeting in the week. */
    public Set<Id> jaMarcados = new Set<Id>();
  }

  /**
   * Completes the source result and reads the rest: the decision-maker (whoId, contacto) of a candidate linked to an
   * Opportunity, the channel of its contact, Auto resolved to Visita, Mensagem or Chamada, the holidays, the busy
   * periods and the records already planned. Queries: at most 6, whatever the number of candidates.
   */
  public static Entrada carregar(
    LOBA_AC_PlanoJanela janela,
    LOBA_AC_PlanoFontes.Resultado fontes
  );
}
```

```apex
public with sharing class LOBA_AC_PlaneadorSemana {
  /** Pure: same input, same plan. Reads the planner keys through LOBA_AC_PlanoConfig; queries nothing. */
  public static LOBA_AC_PlanoSemana planear(
    LOBA_AC_PlanoFactos.Entrada entrada
  );
  @TestVisible
  private static Datetime slotStart(Date day, String slot); // inZone
  @TestVisible
  private static List<String> freeSlots(
    Date day,
    Datetime now,
    List<LOBA_AC_PlanoFactos.Ocupado> busy
  );
}
```

### 2.4 Stage 3

```apex
public with sharing class LOBA_AC_PlanearSemana {
  public class Request {
    String inicio;
    Boolean proximaSemana;
    String remover;
    String planoAnterior;
  }
  public class Response {
    Boolean sucesso;
    String erro;
    String resumo;
    String plano;
    Integer visitas;
    Integer tarefas;
  }
  @InvocableMethod(label='LOBA AC Planear semana' category='LOBA')
  public static List<Response> planear(List<Request> requests);
  @TestVisible
  private static Set<Integer> numbersIn(String text);
}
```

```apex
public with sharing class LOBA_AC_PlanoSemanaTexto {
  public static String summary(LOBA_AC_PlanoSemana plan); // the chat text
  public static String weekLabel(LOBA_AC_PlanoSemana plan); // «semana 50 · 07 a 11/12/2026»
  public static String period(Date fromDay, Date toDay); // «07 a 11/12/2026», «28/09 a 02/10/2026», «28/12/2026 a 01/01/2027»
  @TestVisible
  private static String weekNumber(String isoWeek);
}
```

```apex
public inherited sharing class LOBA_AC_PlanoSelector {
  /** The user's events tagged with any of these ISO weeks (Id, Subject, WhatId, WhoId, ActivityDate, StartDateTime, OwnerId, LOBA_Plano_Semana__c, CreatedDate, LastModifiedDate). */
  public static List<Event> selectPlanEvents(Id owner, Set<String> weeks);
  /** The user's tasks tagged with any of these ISO weeks (same fields, plus IsClosed). */
  public static List<Task> selectPlanTasks(Id owner, Set<String> weeks);
  /** Re-reads records by Id for a cancel confirmation (tagged, own), same fields. */
  public static List<Event> selectPlanEventsById(Id owner, Set<Id> ids);
  public static List<Task> selectPlanTasksById(Id owner, Set<Id> ids);
  /** The latest tagged week that still has a future event or an open task; null when none. */
  public static String selectLatestOpenPlanWeek(Id owner, Datetime now);
}
```

```apex
public with sharing class LOBA_AC_AgendarSemana {
  public class Request { String plano; }   // required
  public class Response { Boolean sucesso; String erro; String mensagem; Integer visitas; Integer tarefas; String itens = ''; }
  @InvocableMethod(label='LOBA AC Agendar semana' category='LOBA')
  public static List<Response> agendar(List<Request> requests);
}

public with sharing class LOBA_AC_AnularPlano {
  public class Request { String semana; Boolean confirmar; String pedido; }
  public class Response { Boolean sucesso; String erro; String resumo; String pedido = ''; Integer visitas; Integer tarefas; }
  @InvocableMethod(label='LOBA AC Anular plano' category='LOBA')
  public static List<Response> anular(List<Request> requests);
  @TestVisible private static Boolean changedByRep(Datetime created, Datetime lastModified);
}

// LOBA_PR_Pedido gains:  public static final String ANULAR_PLANO = 'anularplano';   (added to KINDS)
```

### 2.5 Stage 4 and the extension point

```apex
public with sharing class LOBA_AC_VerificarPlano {
  /** Appends the planner's semantic problems to `found` (rows, hours, holidays, channel field). No-op when the switch is off and no row is active. */
  public static void check(List<String> found);
  /** Lines for LOBA_AC_VerificarCapacidades (section 8). */
  public static List<String> capabilityLines();
}
```

```apex
// NOT BUILT in 0.4.0 (kept as the design). A client class named in LOBA_Classe__c; loaded with Type.forName; `with sharing`.
public interface LOBA_AC_FontePlanoExtensao {
  List<LOBA_AC_PlanoSemana.Item> itens(LOBA_AC_FontePlanoContexto contexto);
}
public with sharing class LOBA_AC_FontePlanoContexto {
  public Date inicio; public Date fim; public Date hoje; public Id utilizador; public String fonte;
}
```

In 0.4.0 the extension point is not built: a row with `LOBA_Classe__c` filled is invalid («A extensão «x» não está disponível»). Items an extension returns are treated like any candidate (dedup, placement), with `fonte` forced to the row id.

## 3. Settings (`LOBA_Config_Org__mdt`, one record per key; all optional)

Constants live in `LOBA_AC_Config` (stage 1, with the defaults in `DEFAULTS`, the Javadoc line saying what blank means). Switches are read with `isOn`, numbers with `getPositiveInteger`, lists with `getList`. The readers of section 2.1 are the only code that interprets them.

| Constant                  | Key                        | Default in code                                | Meaning                                                                                                     | Reader                    |
| ------------------------- | -------------------------- | ---------------------------------------------- | ----------------------------------------------------------------------------------------------------------- | ------------------------- |
| `CAPABILITY_PLANNER`      | `Capacidade_Planeador`     | blank (off)                                    | The go/no-go switch. Off: the three actions answer that the planner is not switched on and **read nothing** | `enabled()`               |
| `PLAN_DAYS`               | `Plano_Dias`               | `1;2;3;4;5`                                    | ISO weekdays worked. Not taken from Business Hours: an org may store weekends as 24 h                       | `workDays()`              |
| `PLAN_NEXT_WEEK_DAY`      | `Plano_Dia_Proxima_Semana` | `5`                                            | From this ISO weekday on, an empty request plans next week; 8 = never                                       | `nextWeekFromDay()`       |
| `PLAN_VISIT_SLOTS`        | `Plano_Horas_Visita`       | `10:00;11:30;14:30;16:30`                      | Visit start times                                                                                           | `visitSlots()`            |
| `PLAN_VISIT_MINUTES`      | `Plano_Duracao_Visita`     | `60`                                           | Visit length in minutes                                                                                     | `visitMinutes()`          |
| `PLAN_VISITS_PER_DAY`     | `Plano_Visitas_Dia`        | `3`                                            | Visits a day, normal                                                                                        | `visitsPerDay()`          |
| `PLAN_VISITS_PER_DAY_MAX` | `Plano_Visitas_Dia_Max`    | blank: the larger of 4 and `Plano_Visitas_Dia` | Visits a day, maximum (allowed when a place has more must-visits than the normal number)                    | `visitsPerDayMax()`       |
| `PLAN_TASKS_PER_DAY`      | `Plano_Tarefas_Dia`        | `6`                                            | Tasks a day                                                                                                 | `tasksPerDay()`           |
| `PLAN_ONE_PLACE_PER_DAY`  | `Plano_Um_Local_Por_Dia`   | `sim`                                          | A day holds the visits of one place; «não» lets a day take several                                          | `onePlacePerDay()`        |
| `PLAN_PLACE`              | `Plano_Local`              | `Account.BillingCity`                          | Default place path of a row without its own `Local`; `a\|b` = first non-blank                               | `placePaths()`            |
| `PLAN_NO_VISIT_PLACES`    | `Plano_Sem_Visita`         | blank                                          | Places (`;` list) whose visits become calls                                                                 | `noVisitPlaces()`         |
| `PLAN_MAX_KM`             | `Plano_Km_Max`             | `50`                                           | Farthest two visits of a day may be; used only when both have coordinates                                   | `maxKm()`                 |
| `PLAN_CHANNEL_FIELD`      | `Plano_Campo_Canal`        | `LOBA_Canal_Preferido__c`                      | Contact field with the preferred channel (how `Auto` decides)                                               | `channelField()`          |
| `PLAN_CHANNEL_VISIT`      | `Plano_Canal_Visita`       | `Presencial`                                   | Channel API value that means a visit                                                                        | `channelVisit()`          |
| `PLAN_CHANNEL_MESSAGE`    | `Plano_Canal_Mensagem`     | `WhatsApp`                                     | Channel API value that means a message                                                                      | `channelMessage()`        |
| `PLAN_SKIP_PLANNED`       | `Plano_Saltar_Ja_Marcados` | `sim`                                          | Leave out a record that already has an open task or a meeting in the week                                   | `skipAlreadyPlanned()`    |
| `TIME_ZONE` (exists)      | `Fuso_Horario`             | blank                                          | Blank: the user's time zone                                                                                 | `LOBA_AC_DataHora.zone()` |

A value that cannot be read (a slot «25:00», a day «9», a duration «abc») never breaks an action: the reader gives the default and `problems()` names the key and the value. A switch value that is neither on nor off is reported like the other switches (`LOBA_AC_Verificar_InterrutorInvalido`).

## 4. The custom metadata type `LOBA_Fonte_Plano__mdt`

Label «LOBA Fonte do plano», plural «LOBA Fontes do plano», visibility Public, shipped **with no records**. The record's `DeveloperName` is the source's id (`Item.fonte`), its `MasterLabel` is the fallback subject. Fields are `SubscriberControlled` and live in `loba-agentes/assistente-comercial/main/default/objects/LOBA_Fonte_Plano__mdt/fields/`.

| API name                    | Type                  | Length / values                                                                   | Meaning                                                                                                                                  |
| --------------------------- | --------------------- | --------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_Ativa__c`             | Checkbox              | default false                                                                     | Row on or off                                                                                                                            |
| `LOBA_Ordem__c`             | Number                | 5, 0                                                                              | Priority: lower comes first, wins duplicates and decides the order of items. Blank counts as last                                        |
| `LOBA_Objeto__c`            | Text                  | 80                                                                                | API name of the object read, e.g. `Opportunity`. Must have `OwnerId`                                                                     |
| `LOBA_Filtro__c`            | Long Text Area        | 4000, 4 lines                                                                     | Conditions in the grammar of section 5. Blank: only the owner condition                                                                  |
| `LOBA_Campo_Data__c`        | Text                  | 80                                                                                | A Date or Datetime field **of the object itself** (no path). Blank: the row has no date                                                  |
| `LOBA_Desvio_Dias__c`       | Number                | 3, 0                                                                              | Days added to that date (−1 = the day before). Only with `Campo_Data`                                                                    |
| `LOBA_Dia_Alvo__c`          | Number                | 2, 0                                                                              | For a row with no date: 1 = first working day, 2 = second, N = the Nth (or the last); blank = the lightest day from the third on         |
| `LOBA_Acao__c`              | Picklist (restricted) | `Visita`, `Chamada`, `Mensagem`, `Tarefa`, `Lembrete`, `Auto` (API value = label) | What the item is. `Auto` = by the contact's channel (rule 8). `Lembrete` is only shown                                                   |
| `LOBA_Ligacao__c`           | Text                  | 80                                                                                | Path to the record the item is linked to (WhatId or WhoId). Blank: the record itself; for an Event or Task row, its own WhatId and WhoId |
| `LOBA_Local__c`             | Text                  | 255                                                                               | Place paths: `a\|b` first non-blank, optional `:N` = first N characters. Blank: `Plano_Local`                                            |
| `LOBA_Assunto__c`           | Text                  | 255                                                                               | Subject template, e.g. `Visita · {Account.Name}`. Blank: the row's label                                                                 |
| `LOBA_Motivo__c`            | Text                  | 255                                                                               | Reason template, the short why shown in the chat. Blank: no reason                                                                       |
| `LOBA_Sem_Proximo_Passo__c` | Checkbox              | default false                                                                     | Keep only records whose linked record has no open task and no future event                                                               |
| `LOBA_Prioridade_Alta__c`   | Checkbox              | default false                                                                     | The task gets Priority High                                                                                                              |
| `LOBA_Classe__c`            | Text                  | 80                                                                                | Extension class (optional; section 2.5)                                                                                                  |

## 5. Filters, templates and paths

### 5.1 The filter grammar

```
filtro      := condicao ( ";" condicao )*            (at most 10 conditions, 4000 characters)
condicao    := caminho  operador  [ valor ]  [ " ou vazio" ]
operador    := "=" | "!=" | "<" | "<=" | ">" | ">=" | "em" | "fora de" | "vazio" | "preenchido"
valor       := the rest of the condition, trimmed (it may contain spaces); at most 255 characters
```

- Conditions are joined with AND. There is no OR except the suffix `ou vazio`.
- `em` and `fora de` take values separated by `|` (`StageName em Negociação|Proposta`); the list may be wrapped in parentheses, which are removed. A value therefore cannot contain `;` or `|`.
- `vazio` and `preenchido` take no value. `ou vazio` is allowed only after `= < <= > >= em` (SOQL `!=` and `NOT IN` already include blanks).
- Operators `< <= > >=` are allowed only on number, currency, percent, date and datetime fields. `= !=` on text, picklist, boolean, reference and the types above; `em` and `fora de` on the same except date-and-time (see «Deviations»). Multi-picklist, long text, address, geolocation, encrypted and base64 fields are not filterable by the grammar.
- **Value typing comes from describe, never from the text.**
  - Picklist: must equal an active API value (a case-insensitive match is accepted and replaced by the API value).
  - Boolean: `true`, `false`, `sim`, `não`, `nao`, any case.
  - Numbers: digits with `.` as decimal point.
  - Date: `yyyy-MM-dd` or a token.
  - Datetime: a date or a token means a local day (in `zone()`): `>=` and `<` compare with that day's 00:00, `<=` and `>` with the next day's 00:00 (so `<= 2026-12-11` includes the whole day), `=` is the whole day (`>= start AND < next start`).
  - Reference: `$EU` (a reference that can point to User), or a 15/18-character Id whose key prefix belongs to one of the field's targets.
  - Text: the literal.
- **Tokens** (case-sensitive, upper case), for date and datetime fields only:
  - `HOJE`, `HOJE+N`, `HOJE-N`: today (`janela.hoje`) plus or minus N calendar days.
  - `INICIO`, `INICIO+N`, `INICIO-N`: the plan's Monday (`janela.segunda`).
  - `FIM`, `FIM+N`, `FIM-N`: the last configured working day of the plan's week (`janela.fim`).
  - `$EU`: the running user's Id.
  - `{Chave}` (optional, built second, cut second): replaced, before typing, by the text of that `LOBA_Config_Org__mdt` key (`[A-Za-z0-9_]+`). A blank or unknown key makes the row invalid. **Not built in 0.4.0:** a `{` in a filter makes the row invalid («Valores entre chavetas ainda não são suportados no filtro»).

### 5.2 Paths and safety

- A path is `Campo`, `Relação.Campo` or `Relação.Relação.Campo`: **at most two relationship hops**. Each hop is a relationship name from describe (`Account`, `RecordType`, `Opportunity`, `Foo__r`); the segment names are matched case-insensitively to describe and **the SOQL uses the describe spelling**, never the row's text.
- A relationship that can point to more than one object (`What`, `Who`, `Owner` and any reference with several targets) allows only the final segment `Name`, and no further hop.
- Every object on the path must be accessible, and the final field must be accessible and, in a filter, filterable (`isFilterable`) and of a type listed above. `Objeto` must exist, be accessible and queryable, and have a filterable `OwnerId`.
- **Values go in only as binds** (`Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE)`), never concatenated. Bind names are `me`, `b0`, `b1` ..., `dFrom`, `dTo`. The condition `OwnerId = :me` is **always** added, so a row can never read another person's records, and the query runs in user mode so field and object security also apply.
- Text that contains quotes, `)`, `--`, `OR`, spaces and so on is only ever a bind value or an invalid value (a picklist or reference value that does not type-check makes the row invalid); it cannot reach the SOQL.

### 5.3 Templates and place paths

- `{expressão}` in `Assunto` and `Motivo`: `expressão := alternativa ("|" alternativa)*`, `alternativa := caminho [":" N]`. The first non-blank alternative wins; `:N` keeps the first N characters. Paths follow 5.2 (read side: accessible; filterable not needed). Examples: `{Account.Name}`, `{Company|Name}`, `{Account.BillingPostalCode:4}`.
- Rendering: Date as `dd/MM`, Datetime as `dd/MM HH:mm` (in `zone()`), picklist by its label, boolean as the labels sim/não, numbers plain, text as is. A blank expression renders as nothing; the result is trimmed and, if blank, falls back to the row's label (`Assunto`) or to nothing (`Motivo`). 255 characters at most.
- `Local` and `Plano_Local` use the same `a|b:N` path syntax (without braces). The place key used for grouping is `LOBA_AC_Pesquisa.plain` of the place text (no case, no accents, single spaces).

### 5.4 The query a row produces

```sql
SELECT Id, OwnerId, <Campo_Data>, <paths of Ligacao, Local, templates, geo, name> FROM <Objeto>
WHERE OwnerId = :me
  AND (<condition 1>) AND (<condition 2>) ...
  AND (<Campo_Data> >= :dFrom AND <Campo_Data> <= :dTo)          -- only with Campo_Data
ORDER BY <Campo_Data> ASC NULLS LAST, Id                          -- without Campo_Data: ORDER BY Id
LIMIT 200
```

`dFrom = hoje − Desvio_Dias` and `dTo = domingo − Desvio_Dias` (the source dates that land between today and the end of the week). For a Datetime field the bounds are the local day starts (`dTo` as the next day's start, exclusive). Example: on Opportunity, `IsClosed = false; StageName em Negociação|Proposta; CloseDate <= FIM+14 ou vazio` gives `(IsClosed = :b0) AND (StageName IN :b1) AND (CloseDate <= :b2 OR CloseDate = null)`.

### 5.5 What makes a row invalid, and how it is reported

A row is invalid (skipped; the other rows still run) when: the object is unknown, not accessible or has no `OwnerId`; the filter does not parse, has more than 10 conditions, names an unknown, inaccessible, unfilterable or over-hopped path, a value that does not type-check, an operator the type does not allow, a token on a non-date field, or `ou vazio` after `!=` or `fora de`; `Campo_Data` is not a Date or Datetime field of the object; `Desvio_Dias` without `Campo_Data`; both `Campo_Data` and `Dia_Alvo`; `Acao` outside the six values; `Lembrete` without `Campo_Data`; `Ligacao`, `Local` or a template path that does not resolve; `Classe` set while the extension point is not built or the class does not exist or does not implement the interface; more than `MAX_ACTIVE` active rows (the extra ones).

Reporting: `LOBA_AC_FiltroPlano.problemas(row)` returns «Fonte_<id>: <reason>.» lines (labels `LOBA_AC_Plano_Fonte*`); the self-check prints them; `LOBA_AC_PlanoFontes.carregar` adds the same text to `Resultado.avisos` and carries on. The rep never sees them.

## 6. JSON shapes

### 6.1 The plan (the hidden output `plano`, `plan.toJson()`)

Compact (`JSON.serialize(this, true)`: nulls left out). Dates are `yyyy-MM-dd`.

```json
{
  "semana": "2026-W50",
  "inicio": "2026-12-07",
  "fim": "2026-12-11",
  "geradoEm": "2026-12-04",
  "itens": [
    {
      "numero": 1,
      "tipo": "Visita",
      "acao": "Visita",
      "fonte": "Exemplo_Fecho",
      "ordem": 21,
      "dia": "2026-12-07",
      "hora": "10:00",
      "fixo": false,
      "whatId": "006…",
      "whoId": "003…",
      "contaId": "001…",
      "conta": "Cliente A",
      "cliente": "Negócio A",
      "contacto": "Maria",
      "local": "Porto",
      "lat": 41.15,
      "lon": -8.61,
      "assunto": "Visita · Cliente A",
      "motivo": "Fecha a 10/12",
      "alta": false
    },
    {
      "numero": 2,
      "tipo": "Ligar",
      "acao": "Visita",
      "fonte": "Exemplo_Fecho",
      "ordem": 21,
      "dia": "2026-12-07",
      "fixo": false,
      "whatId": "006…",
      "assunto": "Marcar visita · Visita · Cliente B",
      "alta": false
    }
  ],
  "lembretes": [
    {
      "tipo": "Lembrete",
      "acao": "Lembrete",
      "fonte": "Exemplo_Evento",
      "dia": "2026-12-09",
      "hora": "15:00",
      "fixo": true,
      "whatId": "006…",
      "assunto": "Evento · Cliente C"
    }
  ],
  "feriados": [{ "dia": "2026-12-08", "nome": "Feriado" }],
  "jaMarcadas": ["Cliente D"],
  "naoCabem": []
}
```

`Item` fields (all public, in this order): `numero` Integer (null on reminders and before numbering), `tipo` String (TYPE_*: what the item finally is), `acao` String (the action resolved before placement: Visita, Chamada, Mensagem, Tarefa, Lembrete; `Auto` never survives; a visit that did not fit keeps `acao` Visita with `tipo` Ligar), `fonte` String (row id), `ordem` Integer (row order), `diaAlvo` Integer (undated target day, cleared after placement), `dia` Date, `hora` String «HH:mm» in zone() (visits and reminders from a Datetime only), `fixo` Boolean (dated by its source), `whatId` Id, `whoId` Id (a Lead or Contact), `contaId` Id, `conta` String (the account's name), `cliente` String (the linked record's name, from `caminhoNome`), `contacto` String (the whoId's name), `local` String (the place text), `lat` Decimal, `lon` Decimal (null without coordinates), `assunto` String, `motivo` String, `alta` Boolean (task priority High). **Removed** from the old Lobite shape: `grupo`, `prospecao`, `oportunidadeId`, `oportunidade`, `regiao`, `contactoId`, `detalhe`, `alerta`, `distanciaKm`, and the constants TYPE_WHATSAPP and TYPE_CONFIRM_CLOSE.

### 6.2 The `itens` AgendarSemana returns

A JSON array of `LOBA_AC_EstadoSemanaRegras.Item` (the shape of the numbered week status, so `LOBA_AC_ApagarAtividade`, `LOBA_AC_Reagendar` and `LOBA_AC_RegistarResultado` keep working on it): one element per record created, with `numero` = **the plan's own number**, `estado` = `POR_FAZER`, `recordId` the new Event or Task Id, `tipo` `REUNIAO` or `TAREFA`, `assunto`, `cliente` = the item's `cliente` else `conta`, `quando` and `dia` for an event, `dia` for a task. Skipped items (repeated, past, failed) are absent, so numbers may have gaps. `''` when nothing was created.

```json
[
  {
    "numero": 1,
    "tipo": "REUNIAO",
    "estado": "POR_FAZER",
    "recordId": "00U…",
    "assunto": "Visita · Cliente A",
    "cliente": "Negócio A",
    "quando": "2026-12-07T10:00:00.000+0000",
    "dia": "2026-12-07"
  },
  {
    "numero": 2,
    "tipo": "TAREFA",
    "estado": "POR_FAZER",
    "recordId": "00T…",
    "assunto": "Marcar visita · Visita · Cliente B",
    "cliente": "Negócio B",
    "dia": "2026-12-07"
  }
]
```

### 6.3 The cancellation token (`pedido` of Anular plano)

`LOBA_PR_Pedido.build(LOBA_PR_Pedido.ANULAR_PLANO, null, null, carga)` with `carga = { "s": ["2026-W50"], "e": [<event Ids shown>], "t": [<task Ids shown>] }` (at most 250 Ids in all: beyond that the preview says so and the token holds the first 250). On confirm: `parse`, `check(parts, ANULAR_PLANO)` (kind and user), then the Ids are re-read in user mode (`PlanoSelector.select…ById`) and **only those still qualifying** are deleted (rule 29). `pedido` is `''` whenever there is nothing to confirm and after any confirm.

## 7. Invocables

All three return one response per request, in order, `String` outputs `''` when empty, and answer first, before anything is read: `sucesso` false and `erro` = `LOBA_AC_Plano_Desligado` when `LOBA_AC_PlanoConfig.enabled()` is false. At most **3 requests** are answered per call (queries per request: rows + about 6, under 30); the others get `erro` = `LOBA_AC_Plano_PedidosDemais`. User-facing descriptions are pt-PT.

**LOBA AC Planear semana** (`LOBA_AC_PlanearSemana.planear`), description: «Prepara o plano da semana do comercial sem gravar nada: visitas, chamadas, mensagens e tarefas vindas das fontes configuradas, por prioridade, com as datas fixas primeiro. Também tira itens de um plano anterior.»

| Input           | Type    | Label, description                                                                                                                                                          |
| --------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `inicio`        | String  | «Dia da semana»: um dia da semana a planear, nas palavras do comercial (30 de novembro, 30/11, 2026-11-30); vazio para esta semana (a partir do dia configurado, a próxima) |
| `proximaSemana` | Boolean | «Próxima semana»: verdadeiro para planear a próxima semana sem indicar um dia                                                                                               |
| `remover`       | String  | «Remover»: números dos itens a tirar do plano anterior, por exemplo «3, 7»; vazio para um plano novo                                                                        |
| `planoAnterior` | String  | «Plano anterior»: o plano (JSON) devolvido antes por esta ação, para lhe tirar itens                                                                                        |

| Output    | Type    | Label, description                                                                   |
| --------- | ------- | ------------------------------------------------------------------------------------ |
| `sucesso` | Boolean | «Sucesso»                                                                            |
| `erro`    | String  | «Erro»: mensagem para o comercial quando não há plano                                |
| `resumo`  | String  | «Resumo»: o plano por dia, com os itens numerados, hora e motivo                     |
| `plano`   | String  | «Plano» (hidden): o plano em JSON, para ajustar ou agendar depois do OK do comercial |
| `visitas` | Integer | «Visitas»                                                                            |
| `tarefas` | Integer | «Tarefas»                                                                            |

`inicio` is parsed with `LOBA_AC_DataHora.parseDay(text, today, Direction.FUTURE)`; a `TypeException` gives `LOBA_AC_Plano_DiaInvalido`. With `remover` not blank the action only adjusts `planoAnterior` (never reads the org): no previous plan, an invalid one, no numbers or unknown numbers each give their own label; the items go out and the rest is renumbered (`PlanoSemana.remove`).

**LOBA AC Agendar semana** (`LOBA_AC_AgendarSemana.agendar`), description: «Põe no calendário do comercial o plano da semana que ele aprovou: uma visita (evento) por visita e uma tarefa por chamada, mensagem ou tarefa, com o motivo. Só cria, nunca altera nem apaga.»

| Input   | Type             | Label, description                                                                               |
| ------- | ---------------- | ------------------------------------------------------------------------------------------------ |
| `plano` | String, required | «Plano»: o plano da semana (JSON) devolvido por LOBA AC Planear semana e aprovado pelo comercial |

| Output     | Type    | Label, description                                                                                                                                              |
| ---------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sucesso`  | Boolean | «Sucesso»                                                                                                                                                       |
| `erro`     | String  | «Erro»: mensagem para o comercial quando nada foi agendado                                                                                                      |
| `mensagem` | String  | «Mensagem»: o que ficou no calendário e nas tarefas, o que não foi criado e porquê, e como desfazer                                                             |
| `visitas`  | Integer | «Visitas criadas»                                                                                                                                               |
| `tarefas`  | Integer | «Tarefas criadas»                                                                                                                                               |
| `itens`    | String  | «Itens» (hidden): o que acabou de ser criado (JSON), com os números do plano que o comercial viu, para apagar um item pelo número; vazio quando nada foi criado |

**LOBA AC Anular plano** (`LOBA_AC_AnularPlano.anular`), description: «Anula um plano da semana posto no calendário pelo agente: primeiro diz o que vai apagar, depois de o comercial responder «sim» apaga só as visitas futuras e as tarefas por fazer desse plano. O que já foi feito e o que ele criou ou alterou à mão fica.»

| Input       | Type    | Label, description                                                                                                                                                     |
| ----------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `semana`    | String  | «Semana»: um dia da semana do plano (ex.: 30/11), «próxima semana» ou a semana do plano (ex.: 2026-W50); vazio ou «esta semana» para o último plano com algo por fazer |
| `confirmar` | Boolean | «Confirmar»: falso só diz o que seria apagado; verdadeiro apaga o que o pedido preparado diz, depois de o comercial responder «sim»                                    |
| `pedido`    | String  | «Pedido»: o pedido preparado (só com confirmar)                                                                                                                        |

| Output    | Type    | Label, description                                                                                       |
| --------- | ------- | -------------------------------------------------------------------------------------------------------- |
| `sucesso` | Boolean | «Sucesso»                                                                                                |
| `erro`    | String  | «Erro»                                                                                                   |
| `resumo`  | String  | «Resumo»: o que vai ser apagado (para confirmar) ou o que foi apagado                                    |
| `pedido`  | String  | «Pedido» (hidden): o pedido preparado, guardado para a confirmação; vazio quando não há nada a confirmar |
| `visitas` | Integer | «Visitas»                                                                                                |
| `tarefas` | Integer | «Tarefas»                                                                                                |

The week of `semana` is found as in Lobite's `weekOf` (`LOBA_AC_Pesquisa.plain`: blank or «esta» = the latest plan with something left, «próxima» = next week, an ISO week as it is, else the week of a day in the rep's words).

## 8. Behaviour: rules a test can check

Numbering of the rules is stable: tests and the build notes cite them (`R1` ...).

**The week and the days**

- **R1 Window.** With `inicio` the week is that day's week. Without it: this week, unless `weekdayIndex(today) + 1 >= nextWeekFromDay()` or `proximaSemana` is true, then next week. `primeiroDia` = later of Monday and today. `fim` = Monday + (max(workDays) − 1). If `fim < today` the answer is the pt-PT «a semana já passou» error and nothing is read.
- **R2 Working days.** The days of the week whose ISO weekday is in `workDays()`, not before `primeiroDia`, not a holiday. Holidays come from `LOBA_AC_Feriados.holidays(primeiroDia, domingo)` (the Business Hours named by `Horario_Empresa`); a holiday on a working day goes into `plan.feriados` and takes no item. (`Feriados` returns Monday–Friday days only.) With no working day left the plan is empty.
- **R3 Zone.** Every day and hour is in `zone()`.

**Sources and candidates**

- **R4 Rows.** Only active valid rows run, in `Ordem` order, at most 20; each reads only the running user's records (`OwnerId = me`) in user mode, LIMIT 200. Within a row, candidates are ordered by source date ascending (blanks last) then Id.
- **R5 Source date.** With `Campo_Data`, the item's day is the date (the local date of a Datetime) plus `Desvio_Dias`. (a) Before today: dropped. (b) After today but before the first working day: the first working day. (c) After the last working day but not after Sunday: the last working day. (d) After Sunday: dropped. (e) On a non-working day inside the week (weekend, a day outside `workDays`, a holiday): the previous working day of the week not before `primeiroDia`, else the next working day, else it does not fit. Such an item has `fixo = true`.
- **R6 Undated.** Without `Campo_Data`, `Dia_Alvo` N is the Nth working day (the last when there are fewer); blank is the lightest day (fewest tasks, first on a tie) among the third working day to the last (or the last, when fewer than three).
- **R7 Link.** `Ligacao` resolves to a record Id: a Lead or Contact goes to `whoId` only (never together with a `whatId`), anything else to `whatId`. Blank `Ligacao`: the record itself; an Event or Task row links to its own `WhatId` and `WhoId`. `cliente` is that record's name, `conta`/`contaId` the Account of the item when the object is Account or has an Account relationship.
- **R8 Contact and Auto.** When `whatId` is an Opportunity and `whoId` is blank, `whoId` is the deal's decision-maker (`LOBA_AC_Config.DECISION_MAKER_ROLE`, primary first). The channel is the API value of `channelField()` on the contact. `Auto` becomes Visita when the channel equals `channelVisit()`, Mensagem when it equals `channelMessage()` (compared without case), else Chamada (also when there is no contact or no channel).
- **R9 No next step.** With `Sem_Proximo_Passo`, a candidate stays only if its linked record (whatId, else whoId) has no open Task and no Event starting from now on, linked to it by WhatId or WhoId.
- **R10 De-duplication.** One candidate per linked record (`whatId` else `whoId`): the lowest `Ordem` wins; the next-lowest candidate's reason is appended to the winner's (`motivo = a + ' · ' + b`, once, only if different). Reminders never de-duplicate and are never de-duplicated. A candidate without a linked record is never merged.
- **R11 Already planned.** With `skipAlreadyPlanned()`, a candidate whose `whatId`, `whoId` or `contaId` has an open Task due, or an Event starting, between Monday and `fim` (the user's own, ignoring records in `registosFonte`, which are the records read by a row that makes items; what only a Lembrete row reads, such as every meeting under a catch-all calendar row, does count; the open tasks and meetings counted are those whose `WhatId` or `WhoId` is that id, so a task on a contact does not flag the contact's account) is left out of the plan and its `cliente` (else `conta`, else `assunto`) goes into `jaMarcadas` once.

**Placement**

- **R12 Visit or call.** `acao` Visita is a visit unless its place key (rule R15) is in `noVisitPlaces()`: then it is a call (`acao` Chamada, `tipo` Ligar), without the «Marcar visita» prefix. Chamada is `tipo` Ligar, Mensagem is Mensagem, Tarefa is Tarefa. A visit that finds no day or slot becomes a call with the subject `LOBA_AC_Plano_MarcarVisita` («Marcar visita · {assunto}»); its `acao` stays Visita, its `tipo` is Ligar, and it is placed as a task (R19).
- **R13 Free slots.** For a day, the slots of `visitSlots()` in `zone()` that are not in the past, and whose `[start, start + visitMinutes)` overlaps no `Ocupado`.
- **R14 Order of work.** Fixed visits first (by `Ordem`), then undated visits by `Ordem` (ties by source order), then tasks: fixed first, then undated.
- **R15 Place.** The place text is `local` (`LOBA_AC_FiltroPlano.local`); its key is `plain` of the text; a blank place is a place of its own («sem local») that groups with nothing.
- **R16 Fixed visits.** A fixed visit takes the first free slot of its own day, whatever the place and the daily number (a free slot is all it needs). It then holds its place and its position for that day: R17 to R19 count it like any visit of the day (the day is no longer «empty», its place is held, and an undated visit must be near it). Without a free slot it becomes a «Marcar visita» call on that day.
- **R17 Undated visits, one place a day** (`onePlacePerDay()` true). The first day (in order) that already holds that place, has room and is near; else the first day with no visit at all (undated or fixed) and a free slot, which then takes the place with capacity `min(free slots, visitsPerDayMax() if the place has more must-visits than visitsPerDay() else visitsPerDay())`; else it does not fit (becomes a call).
- **R18 Undated visits, several places a day** (false). The first day that already holds that place, has room and is near (also to the day's fixed visits); else the first day with room and near, where room is `min(free slots, visitsPerDay())` (`visitsPerDayMax()` for the day's place when it has more must-visits than `visitsPerDay()`); else it does not fit.
- **R19 Distance.** Two visits are near when either has no coordinates or the straight-line distance is at most `maxKm()`. The route of a day starts with the lowest `Ordem`, then always the nearest left (unknown coordinates last); the route takes the day's remaining free slots in time order. With no coordinates anywhere the route is just `Ordem`.
- **R20 Tasks.** Calls, messages, tasks and visits turned into calls take a day: the item's own day (fixed) or its target day (R6), if the day has fewer than `tasksPerDay()` tasks; else the next days, then the previous days; else `naoCabem` gets its `cliente`/`conta`/`assunto`. Tasks have no hour.
- **R21 Reminders.** An item whose action is Lembrete is never placed, counted, numbered or created. It goes into `lembretes` with its real day (from today to Sunday) and its local time when the source is a Datetime (an all-day Event read by `StartDateTime` keeps its own day, `ActivityDate`, with no hour), and is shown under «Já marcado». The Event or Task it reads counts as already planned (R11), as it is by definition already in the calendar.
- **R22 Numbering.** Per working day in order: visits by `hora`, then the tasks in placement order; numbered from 1 over the whole plan. `visits()` counts `tipo` Visita, `tasks()` the rest.

**Writes (`LOBA AC Agendar semana`)**

- **R23 Preconditions.** The plan parses, `geradoEm` is today, and it has items; otherwise the pt-PT error. Items already created by a plan of the same week are skipped (key `assunto|whatId-or-whoId|day`); items in the past (an event whose start has passed, a task due before today) are skipped; the counts are in the message.
- **R24 Event** (a visit): `Subject` = `assunto` (255), `ActivityDateTime` = `inZone(dia, hora)`, `DurationInMinutes` = `visitMinutes()`, `WhatId`, `WhoId`, `Location` = `LOBA_AC_CalendarSelector.addressOf` of the account of `contaId`, else `local`, `Description` = `motivo` + blank line + footer, `ShowAs` Busy, `LOBA_Plano_Semana__c` = ISO week. A Lead in `whoId` is written without `WhatId`.
- **R25 Task** (Ligar, Mensagem, Tarefa): `Subject`, `ActivityDate` = `dia`, `WhatId`, `WhoId`, `Priority` High when `alta` else Normal, `TaskSubtype` Call for Ligar and Task otherwise, `Description` as the event, `LOBA_Plano_Semana__c`.
- **R26 Never `Type`.** Neither `Event.Type` nor `Task.Type` is ever written (not readable in every org).
- **R27 Footer.** The label `LOBA_AC_Plano_Rodape` («Plano da {0} · criado pelo assistente a {1}.»): no client name.
- **R28 Insert.** One `Database.insert(list, false, AccessLevel.USER_MODE)` for all plans; a failure goes back to its item; the answer lists `itens` (section 6.2), the counts, the failures and how to undo («anula o plano da semana de dd/MM»).

**Cancelling (`LOBA AC Anular plano`)**

- **R29 What goes** (ported from Lobite): only records tagged with the plan's week (`LOBA_Plano_Semana__c`), owned by the user, that are still ahead (an Event with `StartDateTime >= now`) or open (a Task not closed), and that the rep did not change after the schedule (`LastModifiedDate` more than 60 seconds after `CreatedDate` means he did: it stays and is counted). Done tasks and past visits stay.
- **R30 Two steps.** `confirmar` false: nothing is deleted; the answer says how many visits and tasks would go and how many stay because the rep changed them, and returns the token with the Ids shown. `confirmar` true: the token is required (the confirm uses the token alone and ignores `semana`) (no token or one of another action or user: its pt-PT refusal), the Ids in it are re-read and re-checked with R29, only those still qualifying are deleted (`Database.delete(list, false, AccessLevel.USER_MODE)`), the answer counts what was deleted, what no longer qualified and any failure. A confirm never deletes by week name alone.

**Self-check (stage 4)**

- **R31 `VerificarConfig`.** `problems` calls `LOBA_AC_PlanoConfig.problems()` and `LOBA_AC_VerificarPlano.check(found)`, which adds: each active row's problems (section 5.5); slots outside the Business Hours' opening times on a working day; a duration that does not fit the slots; `Fuso_Horario` not a time zone (reported once, by the delete's check in `LOBA_AC_VerificarConfig`, so `VerificarPlano` does not repeat it); `Plano_Campo_Canal` not an accessible Contact field, or `Plano_Canal_Visita` / `Plano_Canal_Mensagem` not an active value of it (when it is a picklist); no holiday in the next 12 months in the company's Business Hours; more than 20 active rows. Lines of a key start «Chave: », lines of a row start «Fonte_<id>: ».
- **R32 `VerificarCapacidades`.** Adds «Planear a semana: sim/não (Capacidade_Planeador; N fontes ativas)»; and «Distância entre visitas: não (0 contas com coordenadas)» (sim with the count when at least one Account has `BillingLatitude`).

## 9. Custom Labels

Added only with `python -I scripts/produto/rotulos.py add NAME "value" "short description"` from the repo root. Prefixes: `LOBA_AC_Plano_*` for the planner (all stages), `LOBA_AC_Agendar_*` and `LOBA_AC_Anular_*` if a stage prefers them for the writes. Each builder adds the labels of his own stage; these are shared and must be added by stage 1 first, with exactly these names:

| Label                         | Value                                                             | Used by              |
| ----------------------------- | ----------------------------------------------------------------- | -------------------- |
| `LOBA_AC_Plano_Desligado`     | «O planeamento da semana não está ligado nesta organização.»      | the three invocables |
| `LOBA_AC_Plano_PedidosDemais` | «Só consigo tratar poucos pedidos de cada vez: repete este.»      | the three invocables |
| `LOBA_AC_Plano_MarcarVisita`  | «Marcar visita · {0}»                                             | planner              |
| `LOBA_AC_Plano_Rodape`        | «Plano da {0} · criado pelo assistente a {1}.»                    | Agendar              |
| `LOBA_AC_Plano_SemanaPassou`  | «A semana de {0} já passou: escolhe esta semana ou uma seguinte.» | Janela               |

Everything else (the plan text, the `Cfg*` check lines of stage 1, the `Fonte*` row problems of stage 2a, the Agendar and Anular messages, the capability lines) is the owning stage's, named by area. `rotulos.py check` must be clean at the end of every stage.

## 10. Build stages and file ownership

A builder edits only the files of his stage (his `.cls-meta.xml` files included). Shared files outside a stage are not touched: ask the integrator. Prettier (`npx prettier --write <files>`) before handing over.

| Stage                          | Order                                               | Files                                                                                                                                                                                                                                                                                                                                                                               |
| ------------------------------ | --------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **1 · Settings**               | first                                               | `LOBA_AC_Config.cls` (constants, DEFAULTS); `LOBA_AC_PlanoConfig`, `LOBA_AC_PlanoJanela`, `LOBA_AC_FontePlano`; `objects/LOBA_Fonte_Plano__mdt/` (object and the 15 fields); the five shared labels and the `Cfg*` labels                                                                                                                                                           |
| **2a · Sources**               | after 1, parallel with 2b                           | `LOBA_AC_FiltroPlano`, `LOBA_AC_PlanoFontes` (+ helpers if over 500 lines); the `Fonte*` labels                                                                                                                                                                                                                                                                                     |
| **2b · Placement**             | after 1, parallel with 2a                           | `LOBA_AC_PlanoSemana` (changes), `LOBA_AC_PlanoFactos`, `LOBA_AC_PlaneadorSemana` (+ `LOBA_AC_Planeador*` helpers)                                                                                                                                                                                                                                                                  |
| **3 · Actions**                | after 2a and 2b                                     | `LOBA_AC_PlanearSemana`, `LOBA_AC_PlanoSemanaTexto`, `LOBA_AC_PlanoSelector`, `LOBA_AC_AgendarSemana`, `LOBA_AC_AnularPlano`; `LOBA_PR_Pedido.cls` (the new kind only); `permissionsets/LOBA_Assistente_Comercial.permissionset-meta.xml` (a `classAccesses` entry for each of the three invocables and the helpers they need as entry points); the text, Agendar and Anular labels |
| **4 · Self-check**             | after 3 (the proposer part may start after stage 1) | `LOBA_AC_VerificarPlano`; small calls in `LOBA_AC_VerificarConfig.cls` and `LOBA_AC_VerificarCapacidades.cls`; `scripts/produto/propor_config.py` (+ its selftest); the check labels                                                                                                                                                                                                |
| **Last, optional (not built)** | last                                                | `LOBA_AC_FontePlanoExtensao`, `LOBA_AC_FontePlanoContexto`, the `Classe` handling in `FiltroPlano`/`PlanoFontes` (owners agree in advance: the integrator does it)                                                                                                                                                                                                                  |

Tests (each stage writes its own, as a rep: `LOBA_AC_TestData.createUser('Standard User', 'LOBA_Assistente_Comercial')` plus `LOBA_AC_TestData.grantActivities(user.Id)`, inside `System.runAs`; rows only through `recordsOverride`; no client fields):

| Stage | Test classes                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ----- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1     | `LOBA_AC_PlanoConfigTest` (defaults, every invalid value, `problems`), `LOBA_AC_PlanoJanelaTest` (cutover, weekend, past week, `fim` with other `workDays`), `LOBA_AC_FontePlanoTest` (override, ordering, `MAX_ACTIVE`)                                                                                                                                                                                                                                                                                       |
| 2a    | `LOBA_AC_FiltroPlanoTest` (every operator and token, injection attempts such as `Name = x' OR Id != null` and `Id != null) OR (`, unknown field, three hops, a non-filterable field, an inaccessible field, a picklist value that does not exist, polymorphic `.Name`, templates and place paths), `LOBA_AC_PlanoFontesTest` (rows on standard fields only: Opportunity CloseDate, Lead Status, Quote ExpirationDate, Event Subject; owner isolation; no next step; de-duplication; reminders; source records) |
| 2b    | `LOBA_AC_PlanoSemanaTest` (updated), `LOBA_AC_PlanoFactosTest` (holidays through `Feriados.fixedHolidays`, busy, channels, Auto, already planned), `LOBA_AC_PlaneadorSemanaTest` (Lobite's 27 pure tests ported, built by hand with no DML, plus R5, R12 to R22, null coordinates, reminders, overflow)                                                                                                                                                                                                        |
| 3     | `LOBA_AC_PlanearSemanaTest` (switch off reads nothing, cutover, holiday, adjust), `LOBA_AC_PlanoSemanaTextoTest`, `LOBA_AC_AgendarSemanaTest` (tags, repeats, past items, Lead `whoId`, `itens` numbering, `ApagarAtividade` working on `itens`), `LOBA_AC_AnularPlanoTest` (changed by the rep kept, other weeks kept, token Ids re-checked, token of another user or kind)                                                                                                                                   |
| 4     | `LOBA_AC_VerificarPlanoTest`, additions to the existing `VerificarConfig`/`VerificarCapacidades` tests, `propor_config.py --selftest`                                                                                                                                                                                                                                                                                                                                                                          |

Run in the scratch org `pacoteTeste2` only, serially (`sf apex run test --class-names X --target-org pacoteTeste2 --result-format human --code-coverage --wait 30`), at least 75 % coverage per class; at the end the full suite at 0 failures, `rotulos.py check` clean, `lint_agent.py` at 0 findings on both agent scripts.

### The proposer (stage 4, `propor_config.py`)

Reads the org (read only) and writes planner proposals, every one marked REVER, into the report and, with `--rascunhos`, into `<out>/rever/` (never into `customMetadata/`): describes of Lead, Account, Contact, Event and Task; the holiday count and the weekend-24 h warning of the Business Hours; the number of geocoded accounts; the Lead Status values; the record types of Opportunity and Lead; the most common Event subjects (candidates for Lembrete rows); custom Date fields on Opportunity, Lead and Quote (candidates for date rows); the fill rates of the city fields (`Plano_Local`); the Contact picklists named like a channel; the users' time zones.

## 11. Out of scope

- **Prospects** (nearby establishments filling free slots): not ported. Possible later as an Account row of `LOBA_Fonte_Plano__mdt` with `Dia_Alvo` blank.
- Computing a score or risk: a row reads stored fields only (Lobite's risk is computed live; a row reads the last stored value).
- A new Lightning component, an agent script or a template: the agent side stays in the client's repo; the blocks to copy come after the delivery.
- Editing or moving existing events (that is `LOBA_AC_Reagendar`); deleting one item (that is `LOBA_AC_ApagarAtividade`, which works on the `itens` list).
- `LOBA_AC_FontePlanoExtensao` is designed here and **not built in 0.4.0**; the `{Chave}` tokens are **not built in 0.4.0** either (a `{` makes the row invalid).
- Lobite's own planner is not replaced. Its rules fit as rows (risk Alto and Médio, alerts, closing by Friday, islands through `Plano_Local` and `Plano_Sem_Visita`), which is the proof of reach; a row reads the stored risk, not the live one.

## Deviations

**Stage 2a (sources).** `em` and `fora de` are refused on a datetime field (section 5.1 lists datetime among the types that allow them, but a list of instants has no sense next to the whole-day rules; use `>=`, `<`, `=` with a day). `desvioDias` 0 without `Campo_Data` is accepted (a metadata number cannot be told from blank); only a non-zero offset without a date is invalid. R10 appends only the next-lowest candidate's reason, not those of further duplicates. An item's `local` and `motivo` are null (left out of the JSON) when blank, not ''. `LOBA_AC_FiltroPlano.expressaoLocal(fonte)` is added (public): the row's `Local`, else the default place paths the object can read. `LOBA_AC_PlanoCaminho` and `LOBA_AC_PlanoValor` (helpers of 2a) are added to the class list. Describe cannot tell a rep that an object is out of his reach (isAccessible is true for any standard object), so only field-level access is proven by a test.

**Stages 3 and 4, and the sync (2026-12-02).** `Plano_Visitas_Dia_Max` has no default value in the settings table: blank means the larger of 4 and `Plano_Visitas_Dia` (section 3 now says so). The three actions and `LOBA_AC_PlanoSemanaTexto` answer in the order: switch off, the 3-request limit, adjusting a plan (never reads the org), building; the build path catches only `QueryException`. A plan is written in the chat as «- (N) [hh:mm ]assunto — motivo», not «N. », because a numbered list under a day heading that does not start at 1 is renumbered by the chat panel. `LOBA_AC_AgendarSemana` refuses a plan with a blank `semana`, `inicio` or `fim`, and any text `fromJson` cannot read (including the text `null`); an item's repeat key uses what is written (`WhatId`, else `WhoId`), an existing event's day is the local day of `StartDateTime`, and a repeated item is checked before the past check. `LOBA_AC_AnularPlano`'s token holds at most 250 Ids and the preview says so; `weekOf` returns the latest plan for a blank or «esta» request. The week label in the cancel's messages follows `Plano_Dias` (Monday plus `max(workDays) − 1`). `LOBA_AC_PlanoSelector` is a separate class and nothing was added to `LOBA_AC_CalendarSelector` (near the 500-line limit). `LOBA_AC_VerificarPlano` reports no `Fuso_Horario` line of its own (see R31) and keeps two seams, `horarioOverride` and a per-transaction cache of the geocoded-account count, for its tests.

**No production class is over the 500-line rule** of section 2 (checked on 2026-12-02): `LOBA_AC_AgendarSemana` has 499 lines and `LOBA_AC_AnularPlano` exactly 500, so the next change to either needs a helper split first (named `LOBA_AC_Plano*`). Test classes over 500 lines (`LOBA_AC_PlanoFontesTest`, `LOBA_AC_PlanoFontesRegrasTest`, `LOBA_AC_AnularPlanoTest`) are accepted, as elsewhere in the package.

**Review fixes (2026-12-02).** `LOBA_AC_Reagendar` no longer tags the meeting it creates with a plan week (it is the rep's own decision once he moves it, so R29 keeps it and a blank «anula o plano» never targets a phantom plan). The plan's three Event reads leave out invitees' copies (`IsChild`). The filter of a row is read by SOQL, not `getAll()`, which cuts long text to 255 characters; a filter on a whole-number field (Integer, Long) binds an Integer or Long and refuses a value with a fraction. A link must be something a task can hold (Lead, Contact, or a `Task.WhatId` target). `LOBA_AC_DataHora.inZone` reads the zone's offset at the real instant, so a summer-time change day is right. A text limit `:N` has at most four digits.
