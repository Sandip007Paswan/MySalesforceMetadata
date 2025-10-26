public with sharing class RaiseRFQController {

    @AuraEnabled(cacheable=true)
    public static Lead getLeadDetails(Id leadId) {
        return [SELECT Id, Email, Product_with_Quantity__c FROM Lead WHERE Id = :leadId LIMIT 1];
    }

    @AuraEnabled
    public static String createOpportunityFromLead(Id leadId) {
        Lead leadRecord = [SELECT Id, Email, Product_with_Quantity__c FROM Lead WHERE Id = :leadId LIMIT 1];

        List<Contact> contacts = [SELECT Id, Email, AccountId FROM Contact WHERE Email = :leadRecord.Email LIMIT 1];

        if (contacts.isEmpty()) {
            return 'No matching Contact found for the Lead email.';
        }

        Contact matchingContact = contacts[0];

        Account acc = [SELECT Id, Name FROM Account WHERE Id = :matchingContact.AccountId LIMIT 1];

        // Count existing Opportunities to auto-generate next number
        Integer existingCount = [
            SELECT COUNT()
            FROM Opportunity
            WHERE AccountId = :acc.Id AND Name LIKE :acc.Name + ' Opportunity%'
        ];

        Integer count = existingCount + 1;
        String paddedCount = (count < 10) ? '0' + String.valueOf(count) : String.valueOf(count);
        String oppName = acc.Name + ' Opportunity ' + paddedCount;

        Opportunity opp = new Opportunity(
            Name = oppName,
            AccountId = acc.Id,
            ContactId = matchingContact.Id,
            Lead__c = leadRecord.Id,
            Product_with_Quantity__c = leadRecord.Product_with_Quantity__c,
            StageName = 'Qualification',
            CloseDate = Date.today().addDays(7),
            CurrencyIsoCode = 'INR'
        );

        insert opp;
        return 'Opportunity created successfully with Id: ' + opp.Id;
    }
	
}