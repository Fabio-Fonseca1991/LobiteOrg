/**
 * Test fixture, never packaged (the folder test-fixtures/ is outside the package directory).
 * A queued job that leaves a visible mark: an Account named after its label. Used to observe, in a scratch org, what a
 * savepoint rollback does to a job queued after the savepoint (docs/produto/propostas-escrita.md, «Mechanisms proven»).
 */
public with sharing class LOBA_Fixture_Marca implements Queueable {
  public static final String PREFIX = 'LOBA_ENSAIO_';
  private final String label;

  public LOBA_Fixture_Marca(String label) {
    this.label = label;
  }

  public void execute(QueueableContext context) {
    insert new Account(Name = PREFIX + label);
  }
}
