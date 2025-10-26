/*trigger AccountTrigger on Account (after insert, after update) {
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        TallyPrimeIntegration.handleRecordUpdates(Trigger.new, 'Account');
    }
}*/

trigger AccountTrigger on Account (after insert, after update) {
    for (Account acc : Trigger.new) {
        if (acc.GSTIN__c != null && acc.BillingStreet != null) {
            TallyPrimeIntegration.pushAccountLedgerToTallyAsync(acc.Id);
        }
    }
}