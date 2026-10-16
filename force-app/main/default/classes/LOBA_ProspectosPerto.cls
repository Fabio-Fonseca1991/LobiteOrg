/**
 * Nearby prospects for the week plan's free visit slots (Passo 6, "Similar and close" in
 * docs/passo6/agente-comercial-design.md): the rep's establishments of the same category as one of the day's deal
 * visits, Potencial A or B, within 50 km in a straight line; same type first, then those with signals, then the
 * nearest. The caller has already left out accounts with an open deal or a purchase in the last 12 months.
 *
 * @example
 * List<LOBA_ProspectosPerto.Candidate> best = LOBA_ProspectosPerto.rank(prospects, dayVisits, alreadyUsed);
 */
public with sharing class LOBA_ProspectosPerto {
  /** Furthest a prospect may be from the day's visit, in km. */
  public static final Decimal MAX_KM = 50;
  private static final Set<String> GOOD_POTENTIAL = new Set<String>{ 'A', 'B' };

  private LOBA_ProspectosPerto() {
    // Static methods only.
  }

  /**
   * Prospects near a day's visits, best first.
   * @param prospects The rep's establishments that may be visited
   * @param visits That day's deal visits
   * @param used Accounts already in the plan
   * @return Candidates, best first
   */
  public static List<Candidate> rank(
    List<LOBA_PlanoSemanaFactos.Prospect> prospects,
    List<LOBA_PlanoSemanaFactos.Deal> visits,
    Set<Id> used
  ) {
    List<Candidate> ranked = new List<Candidate>();
    for (LOBA_PlanoSemanaFactos.Prospect prospect : prospects) {
      if (
        used.contains(prospect.accountId) ||
        prospect.place == null ||
        !GOOD_POTENTIAL.contains(prospect.potential)
      ) {
        continue;
      }
      Candidate candidate = nearest(prospect, visits);
      if (candidate != null) {
        ranked.add(candidate);
      }
    }
    ranked.sort(new CandidateOrder());
    return ranked;
  }

  /** The prospect against its nearest visit of the same category within 50 km; null when there is none. */
  private static Candidate nearest(
    LOBA_PlanoSemanaFactos.Prospect prospect,
    List<LOBA_PlanoSemanaFactos.Deal> visits
  ) {
    Candidate best = null;
    Boolean sameType = false;
    for (LOBA_PlanoSemanaFactos.Deal visit : visits) {
      if (visit.place == null || visit.category != prospect.category) {
        continue;
      }
      Decimal km = Decimal.valueOf(
          Location.getDistance(visit.place, prospect.place, 'km')
        )
        .setScale(1);
      if (km > MAX_KM) {
        continue;
      }
      sameType =
        sameType || visit.establishmentType == prospect.establishmentType;
      if (best == null || km < best.km) {
        best = new Candidate(prospect, visit, km);
      }
    }
    if (best != null) {
      best.sameType = sameType;
    }
    return best;
  }

  /** "1,8" or "40" (no ",0"). */
  private static String kmText(Decimal km) {
    String text = String.valueOf(km).replace('.', ',');
    return text.endsWith(',0') ? text.removeEnd(',0') : text;
  }

  /**
   * A prospect for a free slot, with the deal visit it is near.
   */
  public class Candidate {
    /** The prospect. */
    public LOBA_PlanoSemanaFactos.Prospect prospect;
    /** The nearest deal visit of the same category that day. */
    public LOBA_PlanoSemanaFactos.Deal anchor;
    /** Straight-line distance to it, in km (one decimal). */
    public Decimal km;
    /** Same establishment type as one of the day's visits. */
    public Boolean sameType = false;

    /**
     * @param prospect The prospect
     * @param anchor The visit it is near
     * @param km Distance in km
     */
    public Candidate(
      LOBA_PlanoSemanaFactos.Prospect prospect,
      LOBA_PlanoSemanaFactos.Deal anchor,
      Decimal km
    ) {
      this.prospect = prospect;
      this.anchor = anchor;
      this.km = km;
    }

    /**
     * The prospect's visit in the plan.
     * @param day Day
     * @param slot Start, "HH:mm"
     * @return The item
     */
    public LOBA_PlanoSemana.Item item(Date day, String slot) {
      LOBA_PlanoSemana.Item item = new LOBA_PlanoSemana.Item();
      item.tipo = LOBA_PlanoSemana.TYPE_VISIT;
      item.dia = day;
      item.hora = slot;
      item.grupo = LOBA_PlaneadorSemana.GROUP_PROSPECT;
      item.prospecao = true;
      item.contaId = prospect.accountId;
      item.conta = prospect.name;
      item.regiao = prospect.regionLabel;
      item.distanciaKm = km;
      item.assunto = 'Prospeção · ' + prospect.name;
      item.motivo = reason();
      item.detalhe = detail();
      return item;
    }

    /** Short, for the chat: "Hotel 4 estrelas, Potencial A, a 1,8 km, mesmo grupo; cozinha remodelada em 2011, …". */
    private String reason() {
      List<String> parts = new List<String>();
      if (String.isNotBlank(prospect.description)) {
        parts.add(prospect.description);
      }
      parts.add('Potencial ' + prospect.potential);
      parts.add('a ' + kmText(km) + ' km');
      if (sameGroup()) {
        parts.add('mesmo grupo');
      }
      String text = String.join(parts, ', ');
      return prospect.signals.isEmpty()
        ? text
        : text + '; ' + prospect.signals[0];
    }

    /** Full, for the event description: why this prospect, near which visit, every signal. */
    private String detail() {
      List<String> lines = new List<String>{
        'Visita de prospeção: ' +
        (String.isNotBlank(prospect.description)
          ? prospect.description + ', '
          : '') +
        'Potencial ' +
        prospect.potential +
        ', sem oportunidade aberta nem compras nos últimos 12 meses.',
        'A ' +
        kmText(km) +
        ' km de ' +
        anchor.accountName +
        ', visita do mesmo dia' +
        (sameGroup() ? ', e do mesmo grupo.' : '.')
      };
      if (!prospect.signals.isEmpty()) {
        lines.add('Sinais: ' + String.join(prospect.signals, '; ') + '.');
      }
      return String.join(lines, '\n');
    }

    private Boolean sameGroup() {
      return prospect.parentId != null && prospect.parentId == anchor.parentId;
    }
  }

  /**
   * Same type first, then with signals, then nearest, then name.
   */
  private class CandidateOrder implements Comparator<Candidate> {
    /**
     * @param left One candidate
     * @param right Another candidate
     * @return Negative when left comes first
     */
    public Integer compare(Candidate left, Candidate right) {
      if (left.sameType != right.sameType) {
        return left.sameType ? -1 : 1;
      }
      Boolean leftSignals = !left.prospect.signals.isEmpty();
      Boolean rightSignals = !right.prospect.signals.isEmpty();
      if (leftSignals != rightSignals) {
        return leftSignals ? -1 : 1;
      }
      if (left.km != right.km) {
        return left.km < right.km ? -1 : 1;
      }
      return left.prospect.name.compareTo(right.prospect.name);
    }
  }
}
