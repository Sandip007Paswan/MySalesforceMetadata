trigger MikiLeadTrigger on Lead (before update, after insert, after update) {

    // STEP 1: Prevent conversion if Contact email already exists
    if (Trigger.isBefore && Trigger.isUpdate) {
        Set<String> leadEmails = new Set<String>();

        for (Lead l : Trigger.new) {
            Lead oldL = Trigger.oldMap.get(l.Id);
            if (l.Status == 'Converted' && oldL.Status != 'Converted' && String.isNotBlank(l.Email)) {
                leadEmails.add(l.Email.trim().toLowerCase());
            }
        }

        if (!leadEmails.isEmpty()) {
            Map<String, Contact> existingContacts = new Map<String, Contact>();
            for (Contact c : [SELECT Id, Email FROM Contact WHERE Email IN :leadEmails]) {
                existingContacts.put(c.Email.toLowerCase(), c);
            }

            for (Lead l : Trigger.new) {
                Lead oldL = Trigger.oldMap.get(l.Id);
                if (l.Status == 'Converted' && oldL.Status != 'Converted' && String.isNotBlank(l.Email)) {
                    if (existingContacts.containsKey(l.Email.trim().toLowerCase())) {
                        l.addError('Account and Contact already exist for this email.');
                    }
                }
            }
        }
    }

    // STEP 2: Send thank-you email when Lead is inserted
    if (Trigger.isAfter && Trigger.isInsert) {
MikiEmailService.sendNewLeadEmailsMiki(Trigger.new);


    }

    // STEP 3: Create Account, Contact, Opportunity when Lead is marked as Converted
    if (Trigger.isAfter && Trigger.isUpdate) {
        List<Lead> leadsToConvert = new List<Lead>();
        for (Lead l : Trigger.new) {
            Lead oldL = Trigger.oldMap.get(l.Id);
            if (l.Status == 'Converted' && oldL.Status != 'Converted') {
                leadsToConvert.add(l);
            }
        }

        if (!leadsToConvert.isEmpty()) {
            MikiLeadHandler.convertLeads(leadsToConvert);
            MikiEmailService.sendConvertedLeadEmailsMiki(leadsToConvert);
        }
    }
}