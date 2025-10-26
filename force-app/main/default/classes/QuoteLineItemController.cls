public with sharing class QuoteLineItemController {
    
    @AuraEnabled(cacheable=true)
    public static List<QuoteLineItem> getQuoteLineItems(Id quoteId) {
        return [
         SELECT Id, Quantity, UnitPrice, Discount, Description, Product2Id, Product2.Name
         FROM QuoteLineItem
         WHERE QuoteId = :quoteId
        ];
    }

    @AuraEnabled
    public static void updateQuoteLineItems(List<QuoteLineItem> items) {
        update items;
    }
}