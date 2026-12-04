/**
 * The typed value of one field from the user's words, for LOBA_PR_CamposEscrita: a text, a picklist (the label or the API
 * value, a unique part counts), a checkbox (sim / não), a date or a moment (through LOBA_AC_DataHora), and a number,
 * currency or percent in Portuguese forms («1 200,50», «20 000», «8 %»). It also gives a stored value back its type
 * after a JSON round trip. A value that cannot be read throws a ValueException whose message is a short pt-PT sentence
 * for the user. Nothing here reads or writes records.
 */
public with sharing class LOBA_PR_CamposValor {
  /** Most allowed labels named in a message. */
  private static final Integer MAX_NAMED = 15;
  private static final Set<String> YES = new Set<String>{
    'sim',
    's',
    'true',
    '1',
    'yes',
    'verdadeiro'
  };
  private static final Set<String> NO = new Set<String>{
    'nao',
    'n',
    'false',
    '0',
    'no',
    'falso'
  };

  /** A value that cannot be read; the message is what the user sees. */
  public class ValueException extends Exception {
  }

  private LOBA_PR_CamposValor() {
    // Static methods only.
  }

  /**
   * Labels as one text for a message, at most fifteen.
   * @param labels The labels to name
   * @return The labels separated by commas, with a final ellipsis when some are left out
   */
  public static String named(List<String> labels) {
    List<String> shown = new List<String>();
    for (Integer i = 0; i < labels.size() && i < MAX_NAMED; i++) {
      shown.add(labels[i]);
    }
    return String.join(shown, ', ') + (labels.size() > MAX_NAMED ? '…' : '');
  }

  /**
   * The typed value of a field from the user's words.
   * @param field The field's describe
   * @param raw What the user said for it; not blank
   * @return A String (text, picklist API value), Boolean, Date, Datetime, Integer, Long or Decimal
   * @throws ValueException When the words are not a valid value, or the type is not filled by words
   */
  public static Object convert(Schema.DescribeFieldResult field, String raw) {
    String label = field.getLabel();
    switch on field.getType() {
      when STRING, TEXTAREA, EMAIL, PHONE, URL {
        if (raw.length() > field.getLength()) {
          throw new ValueException(
            '«' +
              label +
              '» aceita no máximo ' +
              field.getLength() +
              ' caracteres.'
          );
        }
        return raw;
      }
      when PICKLIST {
        return pickValue(field, raw);
      }
      when BOOLEAN {
        // «Sim.» and «não!» count: only letters and digits are compared.
        String word = LOBA_AC_Pesquisa.plain(raw).replaceAll('[^a-z0-9]', '');
        if (YES.contains(word) || NO.contains(word)) {
          return YES.contains(word);
        }
        throw new ValueException('«' + label + '» tem de ser sim ou não.');
      }
      when DATE {
        return dayOf(label, raw);
      }
      when DATETIME {
        return momentOf(label, raw);
      }
      when DOUBLE, CURRENCY, PERCENT, INTEGER, LONG {
        return numberOf(field, raw);
      }
      when else {
        throw new ValueException(
          'O campo «' + label + '» não se preenche por aqui.'
        );
      }
    }
  }

  private static Object pickValue(
    Schema.DescribeFieldResult field,
    String raw
  ) {
    String wanted = LOBA_AC_Pesquisa.plain(raw);
    List<Schema.PicklistEntry> entries = new List<Schema.PicklistEntry>();
    for (Schema.PicklistEntry entry : field.getPicklistValues()) {
      if (entry.isActive()) {
        entries.add(entry);
      }
    }
    for (Schema.PicklistEntry entry : entries) {
      if (
        LOBA_AC_Pesquisa.plain(entry.getLabel()) == wanted ||
        LOBA_AC_Pesquisa.plain(entry.getValue()) == wanted
      ) {
        return entry.getValue();
      }
    }
    List<Schema.PicklistEntry> partial = new List<Schema.PicklistEntry>();
    if (wanted.length() >= 3) {
      for (Schema.PicklistEntry entry : entries) {
        if (LOBA_AC_Pesquisa.plain(entry.getLabel()).contains(wanted)) {
          partial.add(entry);
        }
      }
    }
    if (partial.size() == 1) {
      return partial[0].getValue();
    }
    List<String> labels = new List<String>();
    for (Schema.PicklistEntry entry : partial.isEmpty() ? entries : partial) {
      labels.add(entry.getLabel());
    }
    if (labels.isEmpty()) {
      throw new ValueException(
        'O campo «' + field.getLabel() + '» não tem valores disponíveis.'
      );
    }
    throw new ValueException(
      partial.isEmpty()
        ? 'Em «' + field.getLabel() + '» podes usar: ' + named(labels) + '.'
        : '«' +
          raw +
          '» pode ser vários valores de «' +
          field.getLabel() +
          '»: ' +
          named(labels) +
          '.'
    );
  }

  private static Date dayOf(String label, String raw) {
    try {
      Date day = LOBA_AC_DataHora.parseDay(
        raw,
        LOBA_AC_DataHora.lisbonDay(Datetime.now()),
        LOBA_AC_DataHora.Direction.FUTURE
      );
      if (day != null) {
        return day;
      }
    } catch (Exception e) {
      // Falls through to the message below.
    }
    throw new ValueException(
      'A data de «' +
        label +
        '» não é válida: «' +
        raw +
        '». Usa por exemplo 15/12/2026.'
    );
  }

  private static Datetime momentOf(String label, String raw) {
    // The day and the time: «2026-12-15 10:30», «15/12/2026 às 10h», «amanhã - 10h» or «15/12/2026 10h30».
    List<Pattern> shapes = new List<Pattern>{
      Pattern.compile('^(\\d{4}-\\d{1,2}-\\d{1,2})[ T]+(.+)$'),
      Pattern.compile('(?i)^(.+?)\\s+(?:às|as|a|-)\\s+(.+)$'),
      Pattern.compile('(?i)^(.+?)\\s+(\\d{1,2}(?::\\d{2}|\\s*h\\s*\\d{0,2}))$')
    };
    Matcher parts;
    for (Pattern shape : shapes) {
      Matcher attempt = shape.matcher(raw);
      if (attempt.find()) {
        parts = attempt;
        break;
      }
    }
    if (parts == null) {
      throw new ValueException(
        'Falta a hora em «' +
          label +
          '»: indica o dia e a hora, por exemplo 15/12/2026 às 10h.'
      );
    }
    try {
      Date day = LOBA_AC_DataHora.parseDay(
        parts.group(1),
        LOBA_AC_DataHora.lisbonDay(Datetime.now()),
        LOBA_AC_DataHora.Direction.FUTURE
      );
      Time moment = LOBA_AC_DataHora.parseTime(parts.group(2));
      if (day != null && moment != null) {
        return LOBA_AC_DataHora.lisbon(day, moment);
      }
    } catch (Exception e) {
      // Falls through to the message below.
    }
    throw new ValueException(
      'O dia ou a hora de «' +
        label +
        '» não são válidos: «' +
        raw +
        '». Usa por exemplo 15/12/2026 às 10h.'
    );
  }

  private static Object numberOf(Schema.DescribeFieldResult field, String raw) {
    Boolean whole =
      field.getType() == Schema.DisplayType.INTEGER ||
      field.getType() == Schema.DisplayType.LONG;
    Decimal amount = readNumber(raw);
    if (amount == null) {
      throw new ValueException(
        '«' + field.getLabel() + '» tem de ser um número, por exemplo 1 200,50.'
      );
    }
    Integer decimals = amount.stripTrailingZeros().scale();
    if (whole && decimals > 0) {
      throw new ValueException(
        '«' + field.getLabel() + '» tem de ser um número inteiro.'
      );
    }
    if (decimals > field.getScale()) {
      throw new ValueException(
        '«' +
          field.getLabel() +
          '» aceita no máximo ' +
          field.getScale() +
          ' casas decimais.'
      );
    }
    checkDigits(field, amount, whole);
    if (field.getType() == Schema.DisplayType.INTEGER) {
      return Integer.valueOf(amount);
    }
    return field.getType() == Schema.DisplayType.LONG
      ? (Object) amount.longValue()
      : (Object) amount;
  }

  /** A number with more digits than the field holds (or than an Integer or Long can) would fail later, at the save. */
  private static void checkDigits(
    Schema.DescribeFieldResult field,
    Decimal amount,
    Boolean whole
  ) {
    Integer digits = whole
      ? field.getDigits()
      : field.getPrecision() - field.getScale();
    Boolean tooBig =
      digits > 0 &&
      amount.abs() >= Decimal.valueOf(10).pow(digits);
    if (field.getType() == Schema.DisplayType.INTEGER) {
      tooBig = tooBig || amount.abs() > 2147483647;
    } else if (field.getType() == Schema.DisplayType.LONG) {
      tooBig = tooBig || amount.abs() > Decimal.valueOf(9223372036854775807L);
    }
    if (tooBig) {
      throw new ValueException(
        '«' +
          field.getLabel() +
          '» tem demasiados dígitos' +
          (digits > 0 ? ': aceita no máximo ' + digits + '.' : '.')
      );
    }
  }

  /** «1 200,50», «20 000», «20.000», «1.5», «12 €», «8 %»: the number in them; null when it is not one. */
  private static Decimal readNumber(String raw) {
    String text = raw.toLowerCase()
      .replace('€', '')
      .replace('%', '')
      .replace('euros', '')
      .replace('euro', '')
      .replace('eur', '')
      .replaceAll('[\\s\\u00A0\\u202F]', '');
    if (!Pattern.matches('^[-+]?[0-9.,]+$', text)) {
      return null;
    }
    if (text.contains(',') && text.contains('.')) {
      // Both: the last one is the decimal separator, the other groups thousands («1.200,50» and «1,200.50»).
      text = text.lastIndexOf(',') > text.lastIndexOf('.')
        ? text.remove('.').replace(',', '.')
        : text.remove(',');
    } else if (text.contains(',')) {
      text = text.replace(',', '.');
    } else if (Pattern.matches('^[-+]?[1-9]\\d{0,2}(\\.\\d{3})+$', text)) {
      // «20.000» is twenty thousand; «0.500» and «1.5» are decimals.
      text = text.remove('.');
    }
    try {
      return Decimal.valueOf(text);
    } catch (Exception e) {
      return null;
    }
  }

  /**
   * A stored value back to the type its field needs (the round trip of LOBA_PR_CamposEscrita.toPayload).
   * @param field The field's describe
   * @param wire The text or Boolean in the payload
   * @return The typed value; null for null. Any broken text throws a platform exception
   */
  public static Object fromWire(Schema.DescribeFieldResult field, Object wire) {
    if (wire == null) {
      return null;
    }
    String text = String.valueOf(wire);
    switch on field.getType() {
      when DATE {
        return Date.valueOf(text);
      }
      when DATETIME {
        return Datetime.valueOfGmt(text);
      }
      when DOUBLE, CURRENCY, PERCENT {
        return Decimal.valueOf(text);
      }
      when INTEGER {
        return Integer.valueOf(text);
      }
      when LONG {
        return Long.valueOf(text);
      }
      when BOOLEAN {
        if (wire instanceof Boolean) {
          return wire;
        }
        if (text != 'true' && text != 'false') {
          throw new ValueException('Not a Boolean: ' + text);
        }
        return Boolean.valueOf(text);
      }
      when else {
        return text;
      }
    }
  }
}
