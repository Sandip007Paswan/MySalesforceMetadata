public class MikiLeadHandler {

 public static void convertLeads(List<Lead> leads) {
        System.debug('🔁 Starting Lead Conversion for: ' + leads.size() + ' leads');

        List<Account> accountsToInsert = new List<Account>();
        Map<Id, Lead> leadMap = new Map<Id, Lead>();

        for (Lead l : leads) {
            System.debug('➡️ Preparing Account for Lead: ' + l.Id);
            Account acc = new Account(Name = l.Company);
            accountsToInsert.add(acc);
            leadMap.put(l.Id, l);
        }

        Database.SaveResult[] accResults = Database.insert(accountsToInsert, false);

        List<Account> insertedAccounts = new List<Account>();
        List<Lead> validLeads = new List<Lead>();

        for (Integer i = 0; i < accResults.size(); i++) {
            if (accResults[i].isSuccess()) {
                insertedAccounts.add(accountsToInsert[i]);
                validLeads.add(leads[i]);
                System.debug('✅ Account created for Lead: ' + leads[i].Id);
            } else {
                System.debug('❌ Account insert failed for Lead: ' + leads[i].Id + ' → ' + accResults[i].getErrors()[0].getMessage());
            }
        }

        if (insertedAccounts.isEmpty()) {
            System.debug('❌ No Accounts created. Aborting conversion.');
            return;
        }

        List<Contact> contactsToInsert = new List<Contact>();
        for (Integer i = 0; i < validLeads.size(); i++) {
            Lead l = validLeads[i];
            Account acc = insertedAccounts[i];

            System.debug('➡️ Preparing Contact for Lead: ' + l.Id);
            Contact con = new Contact(
                FirstName = l.FirstName,
                LastName = l.LastName,
                Email = l.Email,
                Phone = l.Phone,
                AccountId = acc.Id
            );
            contactsToInsert.add(con);
        }

        Database.SaveResult[] conResults = Database.insert(contactsToInsert, false);

        List<Contact> insertedContacts = new List<Contact>();
        List<Opportunity> oppsToInsert = new List<Opportunity>();
        List<Lead> leadsToUpdate = new List<Lead>();

        for (Integer i = 0; i < conResults.size(); i++) {
            if (conResults[i].isSuccess()) {
                Contact con = contactsToInsert[i];
                insertedContacts.add(con);

                Lead l = validLeads[i];
                Account acc = insertedAccounts[i];

                Opportunity opp = new Opportunity(
                    Name = 'RFQ - ' + l.Company,
                    AccountId = acc.Id,
                    StageName = 'Qualification',
                    CloseDate = Date.today().addDays(30),
                        CurrencyIsoCode = 'INR',
 					   Type = 'New Business',
 					   LeadSource = 'Website',
                      Primary_Contact__c = con.Id,
                        Lead__c = l.Id ,
  					  Product_with_Quantity__c = l.Product_with_Quantity__c ,
                    Description = 'Converted from Web Inquiry\n\nProducts:\n' + l.Product_with_Quantity__c
                );
                oppsToInsert.add(opp);
                System.debug('✅ Contact created for Lead: ' + l.Id);
            } else {
                System.debug('❌ Contact insert failed for Lead: ' + validLeads[i].Id + ' → ' + conResults[i].getErrors()[0].getMessage());
            }
        }

        if (insertedContacts.isEmpty()) {
            System.debug('❌ No Contacts created. Aborting conversion.');
            return;
        }

        Database.insert(oppsToInsert);
     
     // ✅ Create Opportunity Contact Roles
List<OpportunityContactRole> contactRolesToInsert = new List<OpportunityContactRole>();
for (Integer i = 0; i < insertedContacts.size(); i++) {
    OpportunityContactRole role = new OpportunityContactRole(
        OpportunityId = oppsToInsert[i].Id,
        ContactId = insertedContacts[i].Id,
        Role = 'Decision Maker', // You can change this as needed
        IsPrimary = true
    );
    contactRolesToInsert.add(role);
}

if (!contactRolesToInsert.isEmpty()) {
    insert contactRolesToInsert;
    System.debug('✅ Opportunity Contact Roles inserted: ' + contactRolesToInsert.size());
}
List<Opportunity> oppsToUpdateWithPrimaryContact = new List<Opportunity>();

for (Integer i = 0; i < oppsToInsert.size(); i++) {
    Opportunity opp = oppsToInsert[i];
    Contact con = insertedContacts[i];

    // Set Primary_Contact__c (custom field you depend on for emailing)
    opp.Primary_Contact__c = con.Id;
    oppsToUpdateWithPrimaryContact.add(opp);
}

if (!oppsToUpdateWithPrimaryContact.isEmpty()) {
    update oppsToUpdateWithPrimaryContact;
    System.debug('✅ Updated Opportunities with Primary_Contact__c.');
}

     
     
     
        System.debug('✅ Opportunities inserted: ' + oppsToInsert.size());
   // ✅ After inserting Opportunities, link them back to the Lead
for (Integer i = 0; i < validLeads.size(); i++) {
    Lead oldLead = validLeads[i];
    Opportunity opp = oppsToInsert[i];

    Lead leadToUpdate = oldLead.clone(false, false, false, false);
    leadToUpdate.Id = oldLead.Id;
    leadToUpdate.Opportunity__c = opp.Id;

    leadsToUpdate.add(leadToUpdate);
}
update leadsToUpdate;

System.debug('✅ Lead records updated with Opportunity__c field.');

    }

}