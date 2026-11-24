/**
 * Test fixture, never packaged. What the marked Quote does after an update: queue a job, insert a marked record and send
 * an email, the three things a rehearsal's rollback has to be observed against (docs/produto/propostas-escrita.md).
 * It does nothing unless the Quote's Name starts with LOBA_FIXTURE_ and its Description is the command ENSAIO.
 */
public with sharing class LOBA_Fixture_QuoteAcao {
  public static final String COMMAND = 'LOBA_FIXTURE_ENSAIO';

  /**
   * Runs the side effects for every updated Quote that carries the marker and the command.
   * @param quotes The Quotes of the trigger, after the update.
   */
  public static void run(List<Quote> quotes) {
    for (Quote q : quotes) {
      if (q.Name == COMMAND) {
        System.enqueueJob(new LOBA_Fixture_Marca('trigger'));
        insert new Account(Name = LOBA_Fixture_Marca.PREFIX + 'gatilho');
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ 'ensaio@exemplo.invalid' });
        mail.setSubject('LOBA_FIXTURE ensaio');
        mail.setPlainTextBody(
          'Fixture: este email so deve sair se a transaccao for gravada.'
        );
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
      }
    }
  }
}
