trigger QuoteTrigger on Quote (after update) {
    if (TriggerControl.isQuoteAcceptedHandled) return;

    List<Id> approvedQuoteIds = new List<Id>();

    for (Quote q : Trigger.new) {
        Quote oldQ = Trigger.oldMap.get(q.Id);

        if (q.Status == 'Approved' && oldQ.Status != 'Approved') {
            System.debug('✅ Quote moved to Approved: ' + q.Id);
            approvedQuoteIds.add(q.Id);
        }
        else if (q.Status == 'Accepted' && oldQ.Status != 'Accepted') {
            if (!TriggerControl.isQuoteAcceptedHandled) {
                System.debug('📦 Quote Accepted: ' + q.Id);
                TriggerControl.isQuoteAcceptedHandled = true;
                QuoteAutomationHandler.handleQuoteAccepted(q);
            }
        } 
        else if (q.Status == 'Rejected' && oldQ.Status != 'Rejected') {
            System.debug('❌ Quote Rejected: ' + q.Id);
            QuoteAutomationHandler.handleQuoteRejected(q);
        }
    }

    if (!approvedQuoteIds.isEmpty()) {
        System.debug('🔁 Enqueuing QuoteEmailJob for Quote Ids: ' + approvedQuoteIds);
        System.enqueueJob(new QuoteEmailJob(approvedQuoteIds));
    } else {
        System.debug('⚠️ No quote status changed to Approved.');
    }
}