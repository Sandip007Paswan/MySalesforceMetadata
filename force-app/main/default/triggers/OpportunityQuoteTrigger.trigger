trigger OpportunityQuoteTrigger on Opportunity (after update) {
    if (Trigger.isAfter && Trigger.isUpdate) {
        List<Opportunity> oppsToQuote = new List<Opportunity>();

        for (Opportunity opp : Trigger.new) {
            Opportunity oldOpp = Trigger.oldMap.get(opp.Id);
            if (opp.StageName == 'Proposal/Quote' &&
                oldOpp.StageName != 'Proposal/Quote') {
                oppsToQuote.add(opp);
            }
        }

        if (!oppsToQuote.isEmpty()) {
            QuoteAutomationHandler.handleQuoteCreation(oppsToQuote);
        }
    }
}