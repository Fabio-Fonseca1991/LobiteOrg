/**
 * Reading a planner source's paths on a record and showing the values as text: the value of a path (Relation.Field, null
 * when a relationship on the way is empty), a Date as dd/MM, a Datetime as dd/MM HH:mm in the rep's zone, a picklist by
 * its label, a boolean as the labels sim/não, and the alternatives «a|b:N» of a place or a template (the first non-blank
 * wins, cut to N characters). The paths themselves are checked against describe by LOBA_AC_PlanoCaminho.
 *
 * @example
 * String place = LOBA_AC_PlanoValor.primeiro(opportunity, 'Account.BillingCity:6|Account.Name');
 */
public with sharing class LOBA_AC_PlanoValor {
  private static final Pattern PLACE_ALTERNATIVE = Pattern.compile(
    '^([A-Za-z][A-Za-z0-9_.]*)(?::([0-9]{1,4}))?$'
  );
  private static final Integer MAX_TEXT = 255;

  /**
   * The value of a path on a record; null when a relationship on the way is empty or was not queried.
   * @param registo The record
   * @param caminho The path
   * @return The value
   */
  public static Object ler(SObject registo, String caminho) {
    try {
      List<String> parts = caminho.trim().split('\\.');
      SObject current = registo;
      for (Integer i = 0; i < parts.size() - 1 && current != null; i++) {
        current = current.getSObject(parts[i]);
      }
      return current == null ? null : current.get(parts[parts.size() - 1]);
    } catch (Exception e) {
      return null;
    }
  }

  /**
   * A value as a text for a subject, a reason or a place: a Date as dd/MM, a Datetime as dd/MM HH:mm in the rep's zone,
   * a picklist by its label, a boolean as sim or não, a number plain, a text as it is. '' for an empty value.
   * @param registo The record
   * @param caminho The path
   * @return The text
   */
  public static String texto(SObject registo, String caminho) {
    Object value = ler(registo, caminho);
    if (value == null) {
      return '';
    }
    if (value instanceof Date) {
      return dayMonth((Date) value);
    }
    if (value instanceof Datetime) {
      Datetime moment = (Datetime) value;
      return dayMonth(LOBA_AC_DataHora.localDay(moment)) +
        ' ' +
        LOBA_AC_DataHora.localTime(moment);
    }
    if (value instanceof Boolean) {
      return (Boolean) value
        ? System.Label.LOBA_AC_Plano_FonteSim
        : System.Label.LOBA_AC_Plano_FonteNao;
    }
    if (value instanceof Decimal || value instanceof Double) {
      Decimal amount = value instanceof Double
        ? Decimal.valueOf((Double) value)
        : (Decimal) value;
      return amount.stripTrailingZeros().toPlainString();
    }
    return label(registo, caminho, String.valueOf(value));
  }

  /**
   * The first non-blank alternative of «a|b:N», each a path with an optional character limit.
   * @param registo The record
   * @param alternativas Alternatives separated by «|», e.g. Account.BillingCity:6|Account.Name
   * @return The text; '' when every alternative is blank
   */
  public static String primeiro(SObject registo, String alternativas) {
    for (String alternative : (alternativas ?? '').split('\\|')) {
      Matcher found = PLACE_ALTERNATIVE.matcher(alternative.trim());
      if (!found.matches()) {
        continue;
      }
      String text = texto(registo, found.group(1));
      if (String.isNotBlank(text)) {
        Integer maxLength = found.group(2) == null
          ? null
          : Integer.valueOf(found.group(2));
        return maxLength != null &&
          maxLength > 0 &&
          text.length() > maxLength
          ? text.substring(0, maxLength)
          : text;
      }
    }
    return '';
  }

  /**
   * The paths in «a|b:N»; every one must be a well-formed path with a limit above zero.
   * @param alternativas Alternatives separated by «|»
   * @return The paths, without their limits
   * @throws LOBA_AC_PlanoCaminho.FonteException With the offending alternative when one is malformed
   */
  public static List<String> caminhosDe(String alternativas) {
    List<String> paths = new List<String>();
    for (String alternative : (alternativas ?? '').split('\\|')) {
      Matcher found = PLACE_ALTERNATIVE.matcher(alternative.trim());
      if (
        !found.matches() ||
        !LOBA_AC_PlanoCaminho.isPath(found.group(1)) ||
        (found.group(2) != null &&
        Integer.valueOf(found.group(2)) < 1)
      ) {
        throw new LOBA_AC_PlanoCaminho.FonteException(alternative.trim());
      }
      paths.add(found.group(1));
    }
    return paths;
  }

  /**
   * Cuts a text to what a subject or reason may hold.
   * @param text Any text
   * @return At most 255 characters, trimmed
   */
  public static String cortar(String text) {
    String trimmed = (text ?? '').trim();
    return trimmed.length() > MAX_TEXT
      ? trimmed.substring(0, MAX_TEXT).trim()
      : trimmed;
  }

  private static String label(SObject registo, String caminho, String value) {
    try {
      LOBA_AC_PlanoCaminho.Resolvido field = LOBA_AC_PlanoCaminho.resolver(
        registo.getSObjectType().getDescribe(),
        caminho
      );
      if (
        field.tipo == LOBA_AC_PlanoCaminho.TipoCampo.LISTA &&
        field.etiquetas.containsKey(value)
      ) {
        return field.etiquetas.get(value);
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      return value;
    }
    return value;
  }

  private static String dayMonth(Date day) {
    return String.valueOf(day.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(day.month()).leftPad(2, '0');
  }
}
