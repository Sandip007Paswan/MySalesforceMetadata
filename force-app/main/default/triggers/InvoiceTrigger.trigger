trigger InvoiceTrigger on Invoice__c (after insert, after update) {
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        TallyPrimeIntegration.handleRecordUpdates(Trigger.new, 'Invoice__c');
    }
    
}