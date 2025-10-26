public class QuoteAutomationHandler {

    public static void handleQuoteCreation(List<Opportunity> oppList) {
        Set<Id> oppIds = new Set<Id>();
        for (Opportunity opp : oppList) {
            oppIds.add(opp.Id);
        }

        // 🔹 Fetch OpportunityLineItems
        Map<Id, List<OpportunityLineItem>> oliMap = new Map<Id, List<OpportunityLineItem>>();
        for (OpportunityLineItem oli : [
            SELECT Id, OpportunityId, Quantity, UnitPrice, PricebookEntryId
            FROM OpportunityLineItem
            WHERE OpportunityId IN :oppIds
        ]) {
            if (!oliMap.containsKey(oli.OpportunityId)) {
                oliMap.put(oli.OpportunityId, new List<OpportunityLineItem>());
            }
            oliMap.get(oli.OpportunityId).add(oli);
        }

        // 🔹 Fetch Opportunities with Contact and Account details
        Map<Id, Opportunity> oppMap = new Map<Id, Opportunity>([
            SELECT Id, Name, AccountId, CloseDate, Primary_Contact__c,
                   Primary_Contact__r.FirstName,
                   Primary_Contact__r.LastName,
                   Primary_Contact__r.Email,
                   Primary_Contact__r.Phone,
                   Primary_Contact__r.Fax,
                   Account.Name,
                   Account.BillingStreet, Account.BillingCity, Account.BillingState, Account.BillingPostalCode, Account.BillingCountry,
                   Account.ShippingStreet, Account.ShippingCity, Account.ShippingState, Account.ShippingPostalCode, Account.ShippingCountry
            FROM Opportunity
            WHERE Id IN :oppIds
        ]);

        // 🔹 Create Quotes
        List<Quote> quotesToInsert = new List<Quote>();
        for (Opportunity opp : oppList) {
            if (!oliMap.containsKey(opp.Id)) continue;

            Opportunity fullOpp = oppMap.get(opp.Id);
            Quote q = new Quote(
                Name = fullOpp.Account.Name,
                OpportunityId = fullOpp.Id,
                Status = 'Draft',
                ExpirationDate = Date.today().addDays(30),
                ContactId = fullOpp.Primary_Contact__c,
                Fax = fullOpp.Primary_Contact__r != null ? fullOpp.Primary_Contact__r.Fax : null,
                QuoteToName = fullOpp.Primary_Contact__r != null ? 
                    (fullOpp.Primary_Contact__r.FirstName + ' ' + fullOpp.Primary_Contact__r.LastName).trim() : null,
                Quote_To__c = fullOpp.Primary_Contact__c,
                BillingName = fullOpp.Account.Name,
                ShippingName = fullOpp.Account.Name,
                Email = fullOpp.Primary_Contact__r != null ? fullOpp.Primary_Contact__r.Email : null,
                Phone = fullOpp.Primary_Contact__r != null ? fullOpp.Primary_Contact__r.Phone : null
            );
            quotesToInsert.add(q);
        }
        insert quotesToInsert;

        // 🔹 Create QuoteLineItems
        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        for (Quote q : quotesToInsert) {
            Opportunity opp = oppMap.get(q.OpportunityId);
            for (OpportunityLineItem oli : oliMap.get(opp.Id)) {
                qlis.add(new QuoteLineItem(
                    QuoteId = q.Id,
                    Quantity = oli.Quantity,
                    UnitPrice = oli.UnitPrice,
                    PricebookEntryId = oli.PricebookEntryId
                ));
            }
        }
        insert qlis;
    }

    public static void handleQuoteAccepted(Quote q) {
        Opportunity opp = [
            SELECT Id, Pricebook2Id, AccountId, Name
            FROM Opportunity
            WHERE Id = :q.OpportunityId
            LIMIT 1
        ];

        List<QuoteLineItem> qlis = [
            SELECT Quantity, UnitPrice, PricebookEntryId
            FROM QuoteLineItem
            WHERE QuoteId = :q.Id
        ];

        // Create Order
        Order ord = new Order(
            Name = 'Order for ' + q.Name,
            AccountId = q.AccountId,
            ContractId = q.ContractId,
            OpportunityId = q.OpportunityId,
            QuoteId = q.Id,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            EndDate = Date.today().addMonths(1),
            Pricebook2Id = q.Pricebook2Id,

            CurrencyIsoCode = q.CurrencyIsoCode
        );
        insert ord;

        update new Quote(Id = q.Id, Order__c = ord.Id);

        // Create Order Items & collect PricebookEntryIds
        List<OrderItem> orderItems = new List<OrderItem>();
        Set<Id> pbEntryIds = new Set<Id>();
        for (QuoteLineItem qli : qlis) {
            pbEntryIds.add(qli.PricebookEntryId);
            orderItems.add(new OrderItem(
                OrderId = ord.Id,
                Quantity = qli.Quantity,
                UnitPrice = qli.UnitPrice,
                PricebookEntryId = qli.PricebookEntryId
            ));
        }
        insert orderItems;

        // Fetch Product2Id from PricebookEntry
        Map<Id, PricebookEntry> pbeMap = new Map<Id, PricebookEntry>(
            [SELECT Id, Product2Id FROM PricebookEntry WHERE Id IN :pbEntryIds]
        );
        
   

        // Create Invoice
        Invoice__c inv = new Invoice__c(
            Invoice_Name__c = 'Invoice for ' + q.Name,
            BillingAccount__c = q.AccountId,
            Order__c = ord.Id,
            Status__c = 'Draft',
            InvoiceDate__c = Date.today(),
            DueDate__c = Date.today().addDays(15),
            CurrencyIsoCode = q.CurrencyIsoCode
        );
        insert inv;

       
        // Create Invoice Lines
        List<Invoice_Line__c> invoiceLines = new List<Invoice_Line__c>();
        for (OrderItem oi : orderItems) {
            Id pbeId = oi.PricebookEntryId;
            Id productId = pbeMap.containsKey(pbeId) ? pbeMap.get(pbeId).Product2Id : null;
        
            invoiceLines.add(new Invoice_Line__c(
                Invoice1__c = inv.Id,
                Quantity__c = oi.Quantity,
                UnitPrice__c = oi.UnitPrice,
                Product2__c = productId  // 🔹 Add lookup field to Product2
            ));
        }
        insert invoiceLines;


      
        System.enqueueJob(new InvoiceEmailJob(new List<Id>{inv.Id}));
        // Update Opportunity
        opp.StageName = 'Closed Won';
        update opp;
        
            // ✅ Send Quote Accepted Email
    QuoteEmailJob.sendQuoteAcceptedEmail(q, ord);
    }

    public static void handleQuoteRejected(Quote q) {
        Opportunity opp = [
            SELECT Id, StageName
            FROM Opportunity
            WHERE Id = :q.OpportunityId
            LIMIT 1
        ];
        opp.StageName = 'Closed Lost';
        update opp;

        QuoteEmailJob.sendQuoteRejectedEmail(q);
    }
}