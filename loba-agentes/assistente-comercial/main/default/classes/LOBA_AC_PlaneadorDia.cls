/**
 * One working day of the week plan, as LOBA_AC_PlaneadorSemana fills it: the free visit slots, the visits on a fixed
 * hour, the visits that share the day (with the places they hold), the tasks and the route of the day. Pure data and
 * logic: no queries, no settings (the planner hands in the limits).
 */
public with sharing class LOBA_AC_PlaneadorDia {
  /** The day. */
  public Date dia;
  /** Visit slots still free, "HH:mm", in time order. */
  public List<String> livres;
  /** Visits dated by their source: they already took their slot. */
  public List<LOBA_AC_PlanoSemana.Item> fixas = new List<LOBA_AC_PlanoSemana.Item>();
  /** Undated visits placed on the day, in the order they were placed (the first has the lowest row order). */
  public List<LOBA_AC_PlanoSemana.Item> visitas = new List<LOBA_AC_PlanoSemana.Item>();
  /** Calls, messages and tasks of the day, in placement order. */
  public List<LOBA_AC_PlanoSemana.Item> tarefas = new List<LOBA_AC_PlanoSemana.Item>();
  /** Place keys of the dated and undated visits (a blank place is never held). */
  public Set<String> locais = new Set<String>();
  /** How many undated visits the day may take; set by the first one. */
  public Integer capacidade = 0;

  /**
   * @param dia The day
   * @param livres Its free slots, in time order
   */
  public LOBA_AC_PlaneadorDia(Date dia, List<String> livres) {
    this.dia = dia;
    this.livres = livres;
  }

  /**
   * @return True when the day has no undated visit yet
   */
  public Boolean isEmpty() {
    return visitas.isEmpty();
  }

  /**
   * @return True when a dated visit holds the day
   */
  public Boolean hasFixed() {
    return !fixas.isEmpty();
  }

  /**
   * @return True when the day can take one more undated visit (the first one, on a day with only dated visits, when
   * a slot is left)
   */
  public Boolean hasRoom() {
    return visitas.isEmpty()
      ? !livres.isEmpty() && hasFixed()
      : visitas.size() < capacidade;
  }

  /**
   * Whether an item is near every visit of the day, dated or not: either place unknown counts as near.
   * @param item The candidate visit
   * @param maxKm Farthest apart two visits of a day may be, km in a straight line
   * @return True when it can share the day
   */
  public Boolean isNear(LOBA_AC_PlanoSemana.Item item, Decimal maxKm) {
    for (
      List<LOBA_AC_PlanoSemana.Item> known : new List<List<LOBA_AC_PlanoSemana.Item>>{
        fixas,
        visitas
      }
    ) {
      for (LOBA_AC_PlanoSemana.Item visit : known) {
        Decimal km = kmBetween(visit, item);
        if (km != null && km > maxKm) {
          return false;
        }
      }
    }
    return true;
  }

  /**
   * Gives a dated visit the first free slot of the day.
   * @param item The visit
   * @return False when the day has no free slot left
   */
  public Boolean takeFixed(LOBA_AC_PlanoSemana.Item item) {
    if (livres.isEmpty()) {
      return false;
    }
    item.hora = livres.remove(0);
    item.dia = dia;
    fixas.add(item);
    String key = LOBA_AC_Pesquisa.plain(item.local);
    if (String.isNotBlank(key)) {
      locais.add(key);
    }
    return true;
  }

  /**
   * Adds an undated visit; the first one of the day sets how many the day takes.
   * @param item The visit
   * @param placeKey Its place key ('' when blank)
   * @param capacity How many undated visits the day may take, when this is the first
   */
  public void add(
    LOBA_AC_PlanoSemana.Item item,
    String placeKey,
    Integer capacity
  ) {
    if (visitas.isEmpty()) {
      capacidade = Math.min(livres.size(), capacity);
    }
    visitas.add(item);
    if (String.isNotBlank(placeKey)) {
      locais.add(placeKey);
    }
  }

  /**
   * The day's items in reading order: the visits by hour (the dated ones on their slot, the others in driving order
   * on the slots left), then the tasks.
   * @return The items, with dia and hora set on the visits
   */
  public List<LOBA_AC_PlanoSemana.Item> items() {
    List<LOBA_AC_PlanoSemana.Item> placed = new List<LOBA_AC_PlanoSemana.Item>(
      fixas
    );
    Integer slot = 0;
    for (LOBA_AC_PlanoSemana.Item visit : route()) {
      visit.hora = livres[slot++];
      visit.dia = dia;
      placed.add(visit);
    }
    Map<String, LOBA_AC_PlanoSemana.Item> byHour = new Map<String, LOBA_AC_PlanoSemana.Item>();
    for (LOBA_AC_PlanoSemana.Item visit : placed) {
      byHour.put(visit.hora, visit);
    }
    List<String> hours = new List<String>(byHour.keySet());
    hours.sort();
    List<LOBA_AC_PlanoSemana.Item> result = new List<LOBA_AC_PlanoSemana.Item>();
    for (String hour : hours) {
      result.add(byHour.get(hour));
    }
    result.addAll(tarefas);
    return result;
  }

  /** The undated visits in driving order: the first placed, then always the nearest left (unknown places last). */
  private List<LOBA_AC_PlanoSemana.Item> route() {
    List<LOBA_AC_PlanoSemana.Item> left = new List<LOBA_AC_PlanoSemana.Item>(
      visitas
    );
    List<LOBA_AC_PlanoSemana.Item> ordered = new List<LOBA_AC_PlanoSemana.Item>();
    while (!left.isEmpty()) {
      Integer nearest = 0;
      if (!ordered.isEmpty()) {
        LOBA_AC_PlanoSemana.Item here = ordered[ordered.size() - 1];
        Decimal best;
        for (Integer i = 0; i < left.size(); i++) {
          Decimal km = kmBetween(here, left[i]);
          if (km != null && (best == null || km < best)) {
            best = km;
            nearest = i;
          }
        }
      }
      ordered.add(left.remove(nearest));
    }
    return ordered;
  }

  /** Straight-line km between two items' places; null when either has no coordinates. */
  @TestVisible
  private static Decimal kmBetween(
    LOBA_AC_PlanoSemana.Item origin,
    LOBA_AC_PlanoSemana.Item destination
  ) {
    if (
      origin.lat == null ||
      origin.lon == null ||
      destination.lat == null ||
      destination.lon == null
    ) {
      return null;
    }
    return Decimal.valueOf(
      Location.getDistance(
        Location.newInstance(
          origin.lat.doubleValue(),
          origin.lon.doubleValue()
        ),
        Location.newInstance(
          destination.lat.doubleValue(),
          destination.lon.doubleValue()
        ),
        'km'
      )
    );
  }
}
