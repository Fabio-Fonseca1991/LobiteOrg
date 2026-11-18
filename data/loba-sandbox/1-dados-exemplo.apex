// Assistente Comercial LOBA, sandbox agentsdev: fictional demo records on LOBA's model (Phase 1), all owned by the
// sales rep, so every action has something to show: 6 client accounts, 9 contacts, 10 open deals (on the record
// types and stages the running user can use, read from the org and the config; never named here), decision-makers, past and future tasks and meetings (this week's ended
// meetings without Resultado, so «Como vai a minha semana?» asks about them) and 4 client emails to answer.
// Emails end in @exemplo.invalid. Dates are relative to the day it runs: run 0-limpar first, then this, on demo day.
// The org's own rules are read, never named: contacts take the client record type of the config key
// Tipo_Registo_Contacto_Cliente (LOBA_Config_Org; blank = none is set) and Obrigatorios fills the org's required fields.
// Run: sf apex run --file data/loba-sandbox/1-dados-exemplo.apex --target-org loba

// What the org requires on a record and this script doesn't set (every createable field that can't be null and has no
// default) gets a plausible value of its type, read from the describe: digits with a valid check digit for a tax number
// (a whole word of its API name or label: NIF__c, «N Contribuinte», VatNumber), the first active picklist value, text
// within the length… A required lookup can't be invented and a validation rule's own format isn't read. The same rules
// as LOBA_AC_TestData.fillRequired, which anonymous Apex can't call (a test class).
public class Obrigatorios {
  Integer seq = 0;
  public void preencher(List<SObject> registos) {
    if (registos.isEmpty()) {
      return;
    }
    List<Schema.DescribeFieldResult> campos = new List<Schema.DescribeFieldResult>();
    for (
      Schema.SObjectField campo : registos[0]
        .getSObjectType()
        .getDescribe()
        .fields.getMap()
        .values()
    ) {
      Schema.DescribeFieldResult f = campo.getDescribe();
      if (f.isCreateable() && !f.isNillable() && !f.isDefaultedOnCreate()) {
        campos.add(f);
      }
    }
    for (SObject registo : registos) {
      for (Schema.DescribeFieldResult f : campos) {
        Object v = registo.get(f.getName()) == null ? valor(f) : null;
        if (v != null) {
          registo.put(f.getName(), v);
        }
      }
    }
  }
  Object valor(Schema.DescribeFieldResult f) {
    seq++;
    String palavras = (f.getName() +
      ' ' +
      f.getLabel())
      .replaceAll('([a-z])([A-Z])', '$1 $2')
      .replaceAll('([A-Z]+)([A-Z][a-z])', '$1 $2')
      .replaceAll('[^A-Za-z]+', ' ')
      .toLowerCase();
    Boolean fiscal = Pattern.matches(
      '.* (nif|nipc|vat|tin|tax|contribuinte|fiscal) .*',
      ' ' + palavras + ' '
    );
    switch on f.getType() {
      when STRING, TEXTAREA, ENCRYPTEDSTRING, COMBOBOX {
        return (fiscal ? nif() : 'Demo ' + seq).right(f.getLength());
      }
      when EMAIL {
        return 'demo' + seq + '@exemplo.invalid';
      }
      when PHONE {
        return '+351210000000';
      }
      when URL {
        return 'https://exemplo.invalid';
      }
      when PICKLIST, MULTIPICKLIST {
        for (Schema.PicklistEntry opcao : f.getPicklistValues()) {
          if (opcao.isActive()) {
            return opcao.getValue();
          }
        }
        return null;
      }
      when DOUBLE, CURRENCY, PERCENT {
        Decimal um = f.getPrecision() > f.getScale() ? 1 : 0;
        return fiscal &&
          f.getScale() == 0 &&
          f.getPrecision() >= 9
          ? Decimal.valueOf(nif())
          : um;
      }
      when INTEGER {
        return 1;
      }
      when DATE {
        return Date.today();
      }
      when DATETIME {
        return Datetime.now();
      }
      when TIME {
        return Time.newInstance(9, 0, 0, 0);
      }
      when else {
        return null;
      }
    }
  }
  // A made-up Portuguese tax number (NIF) that passes the check digit (mod 11), outside the ranges given to people: from
  // the top of the 99 range down (999999990 is the generic «consumidor final» number), one for each field filled.
  String nif() {
    String corpo = String.valueOf(99999999 - seq);
    Integer soma = 0;
    for (Integer i = 0; i < 8; i++) {
      soma += Integer.valueOf(corpo.substring(i, i + 1)) * (9 - i);
    }
    Integer resto = Math.mod(soma, 11);
    return corpo + (resto < 2 ? 0 : 11 - resto);
  }
}
Obrigatorios camposObrigatorios = new Obrigatorios();

String MARCA = '[Demo Assistente Comercial]';
String REP_USERNAME = 'fabio.lobatico26@loba.com.agentsdev';
User rep = [SELECT Id, Email FROM User WHERE Username = :REP_USERNAME LIMIT 1];
if ([SELECT COUNT() FROM Account WHERE Site = :MARCA] > 0) {
  throw new IllegalArgumentException(
    'Os dados de demonstração já existem: corre primeiro 0-limpar.apex'
  );
}
Date hoje = Date.today();
// Opportunity record types the running user can really use (active, available, not Master), narrowed to the config key
// Tipos_Registo when it is filled; the deals take them in turn. With none, RecordTypeId stays unset.
String DECISOR = '';
String TIPO_CLIENTE = '';
Set<String> tiposConfig = new Set<String>();
Map<String, String> etapas = new Map<String, String>();
String TIPO_CONTACTO = '';
for (LOBA_Config_Org__mdt c : LOBA_Config_Org__mdt.getAll().values()) {
  if (String.isBlank(c.LOBA_Valor__c)) {
    continue;
  }
  if (c.DeveloperName == 'Papel_Decisor') {
    DECISOR = c.LOBA_Valor__c.trim();
  }
  if (c.DeveloperName == 'Tipo_Cliente') {
    TIPO_CLIENTE = c.LOBA_Valor__c.trim();
  }
  if (c.DeveloperName == 'Tipos_Registo') {
    for (String n : c.LOBA_Valor__c.split(';')) {
      tiposConfig.add(n.trim());
    }
  }
  if (c.DeveloperName.startsWith('Etapa_')) {
    etapas.put(c.DeveloperName, c.LOBA_Valor__c.trim());
  }
  if (c.DeveloperName == 'Tipo_Registo_Contacto_Cliente') {
    TIPO_CONTACTO = c.LOBA_Valor__c;
  }
}
if (String.isBlank(DECISOR)) {
  throw new IllegalArgumentException(
    'Falta o papel do decisor: preenche Papel_Decisor em LOBA_Config_Org.'
  );
}
List<Id> tiposNegocio = new List<Id>();
for (
  Schema.RecordTypeInfo info : Opportunity.SObjectType.getDescribe()
    .getRecordTypeInfos()
) {
  if (
    info.isActive() &&
    info.isAvailable() &&
    !info.isMaster() &&
    (tiposConfig.isEmpty() || tiposConfig.contains(info.getDeveloperName()))
  ) {
    tiposNegocio.add(info.getRecordTypeId());
  }
}
// The second contact role: the first active role of the org that is not the decision-maker's.
String INFLUENCIADOR = '';
for (
  Schema.PicklistEntry opcao : OpportunityContactRole.Role.getDescribe()
    .getPicklistValues()
) {
  if (opcao.isActive() && INFLUENCIADOR == '' && opcao.getValue() != DECISOR) {
    INFLUENCIADOR = opcao.getValue();
  }
}
// Client contacts' record type: the first active DeveloperName of the config key (";" between several). Never named here.
Id tipoContacto;
Map<String, Schema.RecordTypeInfo> tiposContacto = Contact.SObjectType.getDescribe()
  .getRecordTypeInfosByDeveloperName();
for (String nome : TIPO_CONTACTO.split(';')) {
  Schema.RecordTypeInfo info = tiposContacto.get(nome.trim());
  if (
    tipoContacto == null &&
    info != null &&
    info.isActive() &&
    info.isAvailable()
  ) {
    tipoContacto = info.getRecordTypeId();
  }
}
if (String.isNotBlank(TIPO_CONTACTO) && tipoContacto == null) {
  throw new IllegalArgumentException(
    'Tipo de registo de contacto inexistente ou indisponível para o utilizador: ' +
    TIPO_CONTACTO
  );
}
if (tipoContacto == null && tiposContacto.size() > 1) {
  // Contact has record types (besides Master) and none is configured: the contacts take the running user's default.
  System.debug(
    LoggingLevel.ERROR,
    'AVISO contactos com o tipo de registo predefinido do utilizador: preenche Tipo_Registo_Contacto_Cliente em LOBA_Config_Org'
  );
}

// Accounts: name, city, kind (cliente = the config's Tipo_Cliente; prospect = no type)
List<List<String>> contasDados = new List<List<String>>{
  new List<String>{ 'Transportes Atlântico Norte', 'Porto', 'cliente' },
  new List<String>{ 'Clínica Boa Saúde', 'Lisboa', 'cliente' },
  new List<String>{ 'Vinhos Douro Alto', 'Peso da Régua', 'prospect' },
  new List<String>{ 'Imobiliária Ribeira Nova', 'Lisboa', 'prospect' },
  new List<String>{ 'Escola Digital do Tejo', 'Almada', 'cliente' },
  new List<String>{ 'Seguros Horizonte Azul', 'Coimbra', 'prospect' }
};
List<Account> contas = new List<Account>();
for (List<String> d : contasDados) {
  contas.add(
    new Account(
      Name = d[0],
      BillingCity = d[1],
      BillingCountry = 'Portugal',
      Type = d[2] == 'cliente' && String.isNotBlank(TIPO_CLIENTE)
        ? TIPO_CLIENTE
        : null,
      Site = MARCA,
      Description = MARCA,
      OwnerId = rep.Id
    )
  );
}
camposObrigatorios.preencher(contas);
insert contas;
Map<String, Account> conta = new Map<String, Account>();
for (Account a : contas) {
  conta.put(a.Name, a);
}

// Contacts: account, first, last, title, channel
List<List<String>> pessoas = new List<List<String>>{
  new List<String>{
    'Transportes Atlântico Norte',
    'Marta',
    'Correia',
    'Diretora de Operações',
    'Telefone'
  },
  new List<String>{
    'Transportes Atlântico Norte',
    'Hugo',
    'Pinto',
    'Responsável de TI',
    'Email'
  },
  new List<String>{
    'Clínica Boa Saúde',
    'Sofia',
    'Antunes',
    'Administradora',
    'Presencial'
  },
  new List<String>{
    'Vinhos Douro Alto',
    'Joaquim',
    'Teixeira',
    'CEO',
    'Telefone'
  },
  new List<String>{
    'Imobiliária Ribeira Nova',
    'Rita',
    'Gomes',
    'Diretora Comercial',
    'WhatsApp'
  },
  new List<String>{
    'Imobiliária Ribeira Nova',
    'Nuno',
    'Fonseca',
    'CFO',
    'Email'
  },
  new List<String>{
    'Escola Digital do Tejo',
    'Paulo',
    'Matias',
    'Diretor',
    'Email'
  },
  new List<String>{
    'Seguros Horizonte Azul',
    'Inês',
    'Carvalho',
    'Head of CX',
    'Presencial'
  },
  new List<String>{
    'Seguros Horizonte Azul',
    'Tiago',
    'Rocha',
    'Gestor de Projeto',
    'Email'
  }
};
List<Contact> contactos = new List<Contact>();
for (List<String> p : pessoas) {
  Contact pessoa = new Contact(
    AccountId = conta.get(p[0]).Id,
    FirstName = p[1],
    LastName = p[2],
    Title = p[3],
    LOBA_Canal_Preferido__c = p[4],
    OwnerId = rep.Id,
    Email = (p[1] +
        '.' +
        p[2])
        .toLowerCase()
        .replace('ê', 'e')
        .replace('ú', 'u') + '@exemplo.invalid'
  );
  // By field name: an org without Contact record types has no RecordTypeId field to compile against.
  if (tipoContacto != null) {
    pessoa.put('RecordTypeId', tipoContacto);
  }
  contactos.add(pessoa);
}
camposObrigatorios.preencher(contactos);
insert contactos;
Map<String, Contact> contacto = new Map<String, Contact>();
for (Contact c : contactos) {
  contacto.put(c.FirstName + ' ' + c.LastName, c);
}

// Deals: name, account, record type index (taken in turn from the types the user can use), stage role key (config),
// amount, days to close, next step ('' for none)
List<List<String>> negociosDados = new List<List<String>>{
  new List<String>{
    'Atlântico · Sales Cloud e CPQ',
    'Transportes Atlântico Norte',
    '0',
    'Etapa_Proposta',
    '48000',
    '18',
    'Rever a proposta com a Marta'
  },
  new List<String>{
    'Atlântico · Field Service piloto',
    'Transportes Atlântico Norte',
    '1',
    'Etapa_Qualificar',
    '22000',
    '75',
    ''
  },
  new List<String>{
    'Boa Saúde · Health Cloud',
    'Clínica Boa Saúde',
    '2',
    'Etapa_Qualificar',
    '65000',
    '40',
    'Demo do agendamento de consultas'
  },
  new List<String>{
    'Boa Saúde · Suporte anual',
    'Clínica Boa Saúde',
    '3',
    'Etapa_Negociar',
    '12000',
    '-4',
    'Assinatura do contrato'
  },
  new List<String>{
    'Douro Alto · Experience Cloud B2B',
    'Vinhos Douro Alto',
    '4',
    'Etapa_Qualificar',
    '30000',
    '60',
    ''
  },
  new List<String>{
    'Ribeira Nova · Revisão da org',
    'Imobiliária Ribeira Nova',
    '5',
    'Etapa_Proposta',
    '16500',
    '12',
    ''
  },
  new List<String>{
    'Ribeira Nova · Integração ERP',
    'Imobiliária Ribeira Nova',
    '6',
    'Etapa_Qualificar',
    '27000',
    '35',
    'Workshop técnico com o Nuno'
  },
  new List<String>{
    'Escola do Tejo · Education Cloud',
    'Escola Digital do Tejo',
    '7',
    'Etapa_Negociar',
    '54000',
    '9',
    'Aprovação do conselho'
  },
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Seguros Horizonte Azul',
    '8',
    'Etapa_Proposta',
    '72000',
    '25',
    'Apresentar a proposta à Inês'
  },
  new List<String>{
    'Horizonte Azul · Formação admins',
    'Seguros Horizonte Azul',
    '9',
    'Etapa_Qualificar',
    '6000',
    '90',
    ''
  }
};
List<Opportunity> negocios = new List<Opportunity>();
for (List<String> n : negociosDados) {
  String etapa = etapas.get(n[3]);
  if (etapa == null) {
    throw new IllegalArgumentException(
      'Falta a etapa ' + n[3] + ': preenche-a em LOBA_Config_Org.'
    );
  }
  Opportunity o = new Opportunity(
    Name = n[0],
    AccountId = conta.get(n[1]).Id,
    StageName = etapa,
    Amount = Decimal.valueOf(n[4]),
    CloseDate = hoje.addDays(Integer.valueOf(n[5])),
    OwnerId = rep.Id,
    Description = MARCA
  );
  if (!tiposNegocio.isEmpty()) {
    o.RecordTypeId = tiposNegocio[
      Math.mod(Integer.valueOf(n[2]), tiposNegocio.size())
    ];
  }
  if (n[6] != '') {
    o.NextStep = n[6];
  }
  negocios.add(o);
}
camposObrigatorios.preencher(negocios);
insert negocios;
Map<String, Opportunity> negocio = new Map<String, Opportunity>();
for (Opportunity o : negocios) {
  negocio.put(o.Name, o);
}

// Contact roles: deal, contact, role (some deals without a decision-maker on purpose)
List<List<String>> papeis = new List<List<String>>{
  new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Marta Correia', DECISOR },
  new List<String>{
    'Atlântico · Sales Cloud e CPQ',
    'Hugo Pinto',
    INFLUENCIADOR
  },
  new List<String>{ 'Boa Saúde · Health Cloud', 'Sofia Antunes', DECISOR },
  new List<String>{ 'Boa Saúde · Suporte anual', 'Sofia Antunes', DECISOR },
  new List<String>{
    'Ribeira Nova · Revisão da org',
    'Rita Gomes',
    INFLUENCIADOR
  },
  new List<String>{ 'Ribeira Nova · Integração ERP', 'Nuno Fonseca', DECISOR },
  new List<String>{
    'Escola do Tejo · Education Cloud',
    'Paulo Matias',
    DECISOR
  },
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Inês Carvalho',
    DECISOR
  },
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Tiago Rocha',
    INFLUENCIADOR
  },
  new List<String>{
    'Douro Alto · Experience Cloud B2B',
    'Joaquim Teixeira',
    INFLUENCIADOR
  }
};
List<OpportunityContactRole> roles = new List<OpportunityContactRole>();
for (List<String> p : papeis) {
  roles.add(
    new OpportunityContactRole(
      OpportunityId = negocio.get(p[0]).Id,
      ContactId = contacto.get(p[1]).Id,
      Role = p[2],
      IsPrimary = p[2] == DECISOR
    )
  );
}
insert roles;

// Tasks: deal, contact, subject, days from today (negative = past), done
List<List<String>> tarefasDados = new List<List<String>>{
  new List<String>{
    'Atlântico · Sales Cloud e CPQ',
    'Marta Correia',
    'Chamada · Transportes Atlântico Norte',
    '-3',
    'sim'
  },
  new List<String>{
    'Boa Saúde · Health Cloud',
    'Sofia Antunes',
    'Enviar o guião da demo · Clínica Boa Saúde',
    '-1',
    'não'
  },
  new List<String>{
    'Boa Saúde · Suporte anual',
    'Sofia Antunes',
    'Ligar para fechar o contrato · Clínica Boa Saúde',
    '-1',
    'não'
  },
  new List<String>{
    'Ribeira Nova · Revisão da org',
    'Rita Gomes',
    'WhatsApp · Imobiliária Ribeira Nova',
    '-25',
    'sim'
  },
  new List<String>{
    'Escola do Tejo · Education Cloud',
    'Paulo Matias',
    'Enviar a minuta do contrato · Escola Digital do Tejo',
    '1',
    'não'
  },
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Tiago Rocha',
    'Email · Seguros Horizonte Azul',
    '-6',
    'sim'
  },
  new List<String>{
    'Douro Alto · Experience Cloud B2B',
    'Joaquim Teixeira',
    'Ligar ao Joaquim · Vinhos Douro Alto',
    '2',
    'não'
  }
};
List<Task> tarefas = new List<Task>();
for (List<String> t : tarefasDados) {
  tarefas.add(
    new Task(
      WhatId = negocio.get(t[0]).Id,
      WhoId = contacto.get(t[1]).Id,
      Subject = t[2],
      ActivityDate = hoje.addDays(Integer.valueOf(t[3])),
      Status = t[4] == 'sim' ? 'Completed' : 'Not Started',
      Priority = 'Normal',
      OwnerId = rep.Id
    )
  );
}
camposObrigatorios.preencher(tarefas);
insert tarefas;

// Meetings: deal, contact, subject, days from today, hour (Lisbon). This week's past ones stay without Resultado.
List<List<String>> reunioesDados = new List<List<String>>{
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Inês Carvalho',
    'Visita · Seguros Horizonte Azul',
    '-1',
    '10'
  },
  new List<String>{
    'Ribeira Nova · Integração ERP',
    'Nuno Fonseca',
    'Reunião técnica · Imobiliária Ribeira Nova',
    '-1',
    '15'
  },
  new List<String>{
    'Boa Saúde · Health Cloud',
    'Sofia Antunes',
    'Demo Health Cloud · Clínica Boa Saúde',
    '3',
    '11'
  },
  new List<String>{
    'Escola do Tejo · Education Cloud',
    'Paulo Matias',
    'Reunião com o conselho · Escola Digital do Tejo',
    '6',
    '14'
  }
};
TimeZone lisboa = TimeZone.getTimeZone('Europe/Lisbon');
Map<Id, String> cidade = new Map<Id, String>();
for (Account a : contas) {
  cidade.put(a.Id, a.BillingCity);
}
List<Event> reunioes = new List<Event>();
for (List<String> r : reunioesDados) {
  Date dia = hoje.addDays(Integer.valueOf(r[3]));
  Datetime local = Datetime.newInstanceGmt(
    dia,
    Time.newInstance(Integer.valueOf(r[4]), 0, 0, 0)
  );
  Datetime inicio = local.addSeconds(-lisboa.getOffset(local) / 1000);
  reunioes.add(
    new Event(
      WhatId = negocio.get(r[0]).Id,
      WhoId = contacto.get(r[1]).Id,
      Subject = r[2],
      StartDateTime = inicio,
      EndDateTime = inicio.addHours(1),
      OwnerId = rep.Id,
      Location = cidade.get(negocio.get(r[0]).AccountId)
    )
  );
}
camposObrigatorios.preencher(reunioes);
insert reunioes;

// Client emails to answer: deal, contact, subject, text, hours ago
List<List<String>> emailsDados = new List<List<String>>{
  new List<String>{
    'Atlântico · Sales Cloud e CPQ',
    'Marta Correia',
    'Proposta: dúvida sobre as horas de CPQ',
    'Bom dia, revimos a proposta e temos dúvidas sobre as horas previstas para o CPQ. Conseguimos falar até sexta? É urgente, a administração decide na próxima semana.',
    '4'
  },
  new List<String>{
    'Boa Saúde · Suporte anual',
    'Sofia Antunes',
    'Contrato de suporte',
    'Olá, o contrato já está aprovado do nosso lado. Falta só saber quando começa o suporte. Obrigada.',
    '20'
  },
  new List<String>{
    'Horizonte Azul · Service Cloud',
    'Tiago Rocha',
    'Documentação do projeto',
    'Boa tarde, podem enviar-nos exemplos de projetos Service Cloud semelhantes? Sem urgência.',
    '30'
  },
  new List<String>{
    'Ribeira Nova · Revisão da org',
    'Rita Gomes',
    'Reunião',
    'Olá! Podemos marcar a apresentação da revisão para a próxima semana?',
    '52'
  }
};
List<EmailMessage> emails = new List<EmailMessage>();
for (List<String> e : emailsDados) {
  Contact c = contacto.get(e[1]);
  emails.add(
    new EmailMessage(
      Incoming = true,
      Status = '0',
      Subject = e[2],
      TextBody = e[3],
      FromName = c.FirstName + ' ' + c.LastName,
      FromAddress = c.Email,
      ToAddress = rep.Email,
      MessageDate = Datetime.now().addHours(-Integer.valueOf(e[4])),
      RelatedToId = negocio.get(e[0]).Id
    )
  );
}
insert emails;
List<EmailMessageRelation> ligacoes = new List<EmailMessageRelation>();
for (Integer i = 0; i < emails.size(); i++) {
  ligacoes.add(
    new EmailMessageRelation(
      EmailMessageId = emails[i].Id,
      RelationId = contacto.get(emailsDados[i][1]).Id,
      RelationType = 'FromAddress'
    )
  );
  ligacoes.add(
    new EmailMessageRelation(
      EmailMessageId = emails[i].Id,
      RelationId = rep.Id,
      RelationType = 'ToAddress'
    )
  );
}
insert ligacoes;
System.debug(
  LoggingLevel.ERROR,
  'RESULT ' +
    contas.size() +
    ' contas, ' +
    contactos.size() +
    ' contactos, ' +
    negocios.size() +
    ' oportunidades, ' +
    tarefas.size() +
    ' tarefas, ' +
    reunioes.size() +
    ' reuniões, ' +
    emails.size() +
    ' emails por responder'
);
