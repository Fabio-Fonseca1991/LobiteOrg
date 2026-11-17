// Assistente Comercial LOBA, sandbox agentsdev: fictional demo records on LOBA's model (Phase 1), all owned by the
// sales rep, so every action has something to show: 6 client accounts, 9 contacts, 10 open deals (Greenfield,
// Brownfield, Outros; Discovery → Closing), decision-makers, past and future tasks and meetings (this week's ended
// meetings without Resultado, so «Como vai a minha semana?» asks about them) and 4 client emails to answer.
// Emails end in @exemplo.invalid. Dates are relative to the day it runs: run 0-limpar first, then this, on demo day.
// Run: sf apex run --file data/loba-sandbox/1-dados-exemplo.apex --target-org loba
String MARCA = '[Demo Assistente Comercial]';
String REP_USERNAME = 'fabio.lobatico26@loba.com.agentsdev';
User rep = [SELECT Id, Email FROM User WHERE Username = :REP_USERNAME LIMIT 1];
if ([SELECT COUNT() FROM Account WHERE Site = :MARCA] > 0) {
    throw new IllegalArgumentException('Os dados de demonstração já existem: corre primeiro 0-limpar.apex');
}
Date hoje = Date.today();
Map<String, Id> tipos = new Map<String, Id>();
for (RecordType rt : [SELECT Id, Name, DeveloperName FROM RecordType WHERE SobjectType = 'Opportunity' AND IsActive = TRUE]) {
    tipos.put(rt.Name, rt.Id);
    tipos.put(rt.DeveloperName, rt.Id);
}
String DECISOR = 'Decisão final';
String INFLUENCIADOR = 'Grande influenciador';
for (LOBA_Config_Org__mdt c : LOBA_Config_Org__mdt.getAll().values()) {
    if (c.DeveloperName == 'Papel_Decisor' && String.isNotBlank(c.LOBA_Valor__c)) { DECISOR = c.LOBA_Valor__c; }
}

// Accounts: name, city, type
List<List<String>> contasDados = new List<List<String>>{
    new List<String>{ 'Transportes Atlântico Norte', 'Porto', 'Customer' },
    new List<String>{ 'Clínica Boa Saúde', 'Lisboa', 'Customer' },
    new List<String>{ 'Vinhos Douro Alto', 'Peso da Régua', 'Prospect' },
    new List<String>{ 'Imobiliária Ribeira Nova', 'Lisboa', 'Prospect' },
    new List<String>{ 'Escola Digital do Tejo', 'Almada', 'Customer' },
    new List<String>{ 'Seguros Horizonte Azul', 'Coimbra', 'Prospect' }
};
List<Account> contas = new List<Account>();
for (List<String> d : contasDados) {
    contas.add(new Account(Name = d[0], BillingCity = d[1], BillingCountry = 'Portugal', Type = d[2], Site = MARCA, Description = MARCA, OwnerId = rep.Id));
}
insert contas;
Map<String, Account> conta = new Map<String, Account>();
for (Account a : contas) { conta.put(a.Name, a); }

// Contacts: account, first, last, title, channel
List<List<String>> pessoas = new List<List<String>>{
    new List<String>{ 'Transportes Atlântico Norte', 'Marta', 'Correia', 'Diretora de Operações', 'Telefone' },
    new List<String>{ 'Transportes Atlântico Norte', 'Hugo', 'Pinto', 'Responsável de TI', 'Email' },
    new List<String>{ 'Clínica Boa Saúde', 'Sofia', 'Antunes', 'Administradora', 'Presencial' },
    new List<String>{ 'Vinhos Douro Alto', 'Joaquim', 'Teixeira', 'CEO', 'Telefone' },
    new List<String>{ 'Imobiliária Ribeira Nova', 'Rita', 'Gomes', 'Diretora Comercial', 'WhatsApp' },
    new List<String>{ 'Imobiliária Ribeira Nova', 'Nuno', 'Fonseca', 'CFO', 'Email' },
    new List<String>{ 'Escola Digital do Tejo', 'Paulo', 'Matias', 'Diretor', 'Email' },
    new List<String>{ 'Seguros Horizonte Azul', 'Inês', 'Carvalho', 'Head of CX', 'Presencial' },
    new List<String>{ 'Seguros Horizonte Azul', 'Tiago', 'Rocha', 'Gestor de Projeto', 'Email' }
};
List<Contact> contactos = new List<Contact>();
for (List<String> p : pessoas) {
    contactos.add(new Contact(AccountId = conta.get(p[0]).Id, FirstName = p[1], LastName = p[2], Title = p[3],
        LOBA_Canal_Preferido__c = p[4], OwnerId = rep.Id,
        Email = (p[1] + '.' + p[2]).toLowerCase().replace('ê', 'e').replace('ú', 'u') + '@exemplo.invalid'));
}
insert contactos;
Map<String, Contact> contacto = new Map<String, Contact>();
for (Contact c : contactos) { contacto.put(c.FirstName + ' ' + c.LastName, c); }

// Deals: name, account, record type, stage, amount, days to close, next step ('' for none)
List<List<String>> negociosDados = new List<List<String>>{
    new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Transportes Atlântico Norte', 'Greenfield', 'Proposal', '48000', '18', 'Rever a proposta com a Marta' },
    new List<String>{ 'Atlântico · Field Service piloto', 'Transportes Atlântico Norte', 'Brownfield', 'Discovery', '22000', '75', '' },
    new List<String>{ 'Boa Saúde · Health Cloud', 'Clínica Boa Saúde', 'Greenfield', 'Demonstration', '65000', '40', 'Demo do agendamento de consultas' },
    new List<String>{ 'Boa Saúde · Suporte anual', 'Clínica Boa Saúde', 'Outros', 'Closing', '12000', '-4', 'Assinatura do contrato' },
    new List<String>{ 'Douro Alto · Experience Cloud B2B', 'Vinhos Douro Alto', 'Greenfield', 'Discovery', '30000', '60', '' },
    new List<String>{ 'Ribeira Nova · Revisão da org', 'Imobiliária Ribeira Nova', 'Brownfield', 'Proposal', '16500', '12', '' },
    new List<String>{ 'Ribeira Nova · Integração ERP', 'Imobiliária Ribeira Nova', 'Brownfield', 'Demonstration', '27000', '35', 'Workshop técnico com o Nuno' },
    new List<String>{ 'Escola do Tejo · Education Cloud', 'Escola Digital do Tejo', 'Greenfield', 'Closing', '54000', '9', 'Aprovação do conselho' },
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Seguros Horizonte Azul', 'Greenfield', 'Proposal', '72000', '25', 'Apresentar a proposta à Inês' },
    new List<String>{ 'Horizonte Azul · Formação admins', 'Seguros Horizonte Azul', 'Outros', 'Discovery', '6000', '90', '' }
};
List<Opportunity> negocios = new List<Opportunity>();
for (List<String> n : negociosDados) {
    Opportunity o = new Opportunity(Name = n[0], AccountId = conta.get(n[1]).Id, StageName = n[3], Amount = Decimal.valueOf(n[4]),
        CloseDate = hoje.addDays(Integer.valueOf(n[5])), OwnerId = rep.Id, Description = MARCA);
    if (tipos.containsKey(n[2])) { o.RecordTypeId = tipos.get(n[2]); }
    if (n[6] != '') { o.NextStep = n[6]; }
    negocios.add(o);
}
insert negocios;
Map<String, Opportunity> negocio = new Map<String, Opportunity>();
for (Opportunity o : negocios) { negocio.put(o.Name, o); }

// Contact roles: deal, contact, role (some deals without a decision-maker on purpose)
List<List<String>> papeis = new List<List<String>>{
    new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Marta Correia', DECISOR },
    new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Hugo Pinto', INFLUENCIADOR },
    new List<String>{ 'Boa Saúde · Health Cloud', 'Sofia Antunes', DECISOR },
    new List<String>{ 'Boa Saúde · Suporte anual', 'Sofia Antunes', DECISOR },
    new List<String>{ 'Ribeira Nova · Revisão da org', 'Rita Gomes', INFLUENCIADOR },
    new List<String>{ 'Ribeira Nova · Integração ERP', 'Nuno Fonseca', DECISOR },
    new List<String>{ 'Escola do Tejo · Education Cloud', 'Paulo Matias', DECISOR },
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Inês Carvalho', DECISOR },
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Tiago Rocha', INFLUENCIADOR },
    new List<String>{ 'Douro Alto · Experience Cloud B2B', 'Joaquim Teixeira', INFLUENCIADOR }
};
List<OpportunityContactRole> roles = new List<OpportunityContactRole>();
for (List<String> p : papeis) {
    roles.add(new OpportunityContactRole(OpportunityId = negocio.get(p[0]).Id, ContactId = contacto.get(p[1]).Id, Role = p[2], IsPrimary = p[2] == DECISOR));
}
insert roles;

// Tasks: deal, contact, subject, days from today (negative = past), done
List<List<String>> tarefasDados = new List<List<String>>{
    new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Marta Correia', 'Chamada · Transportes Atlântico Norte', '-3', 'sim' },
    new List<String>{ 'Boa Saúde · Health Cloud', 'Sofia Antunes', 'Enviar o guião da demo · Clínica Boa Saúde', '-1', 'não' },
    new List<String>{ 'Boa Saúde · Suporte anual', 'Sofia Antunes', 'Ligar para fechar o contrato · Clínica Boa Saúde', '-1', 'não' },
    new List<String>{ 'Ribeira Nova · Revisão da org', 'Rita Gomes', 'WhatsApp · Imobiliária Ribeira Nova', '-25', 'sim' },
    new List<String>{ 'Escola do Tejo · Education Cloud', 'Paulo Matias', 'Enviar a minuta do contrato · Escola Digital do Tejo', '1', 'não' },
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Tiago Rocha', 'Email · Seguros Horizonte Azul', '-6', 'sim' },
    new List<String>{ 'Douro Alto · Experience Cloud B2B', 'Joaquim Teixeira', 'Ligar ao Joaquim · Vinhos Douro Alto', '2', 'não' }
};
List<Task> tarefas = new List<Task>();
for (List<String> t : tarefasDados) {
    tarefas.add(new Task(WhatId = negocio.get(t[0]).Id, WhoId = contacto.get(t[1]).Id, Subject = t[2], ActivityDate = hoje.addDays(Integer.valueOf(t[3])),
        Status = t[4] == 'sim' ? 'Completed' : 'Not Started', Priority = 'Normal', OwnerId = rep.Id));
}
insert tarefas;

// Meetings: deal, contact, subject, days from today, hour (Lisbon). This week's past ones stay without Resultado.
List<List<String>> reunioesDados = new List<List<String>>{
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Inês Carvalho', 'Visita · Seguros Horizonte Azul', '-1', '10' },
    new List<String>{ 'Ribeira Nova · Integração ERP', 'Nuno Fonseca', 'Reunião técnica · Imobiliária Ribeira Nova', '-1', '15' },
    new List<String>{ 'Boa Saúde · Health Cloud', 'Sofia Antunes', 'Demo Health Cloud · Clínica Boa Saúde', '3', '11' },
    new List<String>{ 'Escola do Tejo · Education Cloud', 'Paulo Matias', 'Reunião com o conselho · Escola Digital do Tejo', '6', '14' }
};
TimeZone lisboa = TimeZone.getTimeZone('Europe/Lisbon');
Map<Id, String> cidade = new Map<Id, String>();
for (Account a : contas) { cidade.put(a.Id, a.BillingCity); }
List<Event> reunioes = new List<Event>();
for (List<String> r : reunioesDados) {
    Date dia = hoje.addDays(Integer.valueOf(r[3]));
    Datetime local = Datetime.newInstanceGmt(dia, Time.newInstance(Integer.valueOf(r[4]), 0, 0, 0));
    Datetime inicio = local.addSeconds(-lisboa.getOffset(local) / 1000);
    reunioes.add(new Event(WhatId = negocio.get(r[0]).Id, WhoId = contacto.get(r[1]).Id, Subject = r[2], StartDateTime = inicio,
        EndDateTime = inicio.addHours(1), OwnerId = rep.Id, Location = cidade.get(negocio.get(r[0]).AccountId)));
}
insert reunioes;

// Client emails to answer: deal, contact, subject, text, hours ago
List<List<String>> emailsDados = new List<List<String>>{
    new List<String>{ 'Atlântico · Sales Cloud e CPQ', 'Marta Correia', 'Proposta: dúvida sobre as horas de CPQ', 'Bom dia, revimos a proposta e temos dúvidas sobre as horas previstas para o CPQ. Conseguimos falar até sexta? É urgente, a administração decide na próxima semana.', '4' },
    new List<String>{ 'Boa Saúde · Suporte anual', 'Sofia Antunes', 'Contrato de suporte', 'Olá, o contrato já está aprovado do nosso lado. Falta só saber quando começa o suporte. Obrigada.', '20' },
    new List<String>{ 'Horizonte Azul · Service Cloud', 'Tiago Rocha', 'Documentação do projeto', 'Boa tarde, podem enviar-nos exemplos de projetos Service Cloud semelhantes? Sem urgência.', '30' },
    new List<String>{ 'Ribeira Nova · Revisão da org', 'Rita Gomes', 'Reunião', 'Olá! Podemos marcar a apresentação da revisão para a próxima semana?', '52' }
};
List<EmailMessage> emails = new List<EmailMessage>();
for (List<String> e : emailsDados) {
    Contact c = contacto.get(e[1]);
    emails.add(new EmailMessage(Incoming = true, Status = '0', Subject = e[2], TextBody = e[3], FromName = c.FirstName + ' ' + c.LastName,
        FromAddress = c.Email, ToAddress = rep.Email, MessageDate = Datetime.now().addHours(-Integer.valueOf(e[4])), RelatedToId = negocio.get(e[0]).Id));
}
insert emails;
List<EmailMessageRelation> ligacoes = new List<EmailMessageRelation>();
for (Integer i = 0; i < emails.size(); i++) {
    ligacoes.add(new EmailMessageRelation(EmailMessageId = emails[i].Id, RelationId = contacto.get(emailsDados[i][1]).Id, RelationType = 'FromAddress'));
    ligacoes.add(new EmailMessageRelation(EmailMessageId = emails[i].Id, RelationId = rep.Id, RelationType = 'ToAddress'));
}
insert ligacoes;
System.debug(LoggingLevel.ERROR, 'RESULT ' + contas.size() + ' contas, ' + contactos.size() + ' contactos, ' + negocios.size() + ' oportunidades, '
    + tarefas.size() + ' tarefas, ' + reunioes.size() + ' reuniões, ' + emails.size() + ' emails por responder');
