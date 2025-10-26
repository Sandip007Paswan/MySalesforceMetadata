public class InvoiceExtension {
    public Invoice__c invoice { get; set; }
    public List<Invoice_Line__c> InvoiceLines { get; set; }

    public InvoiceExtension(ApexPages.StandardController std) {
        invoice = (Invoice__c)std.getRecord();

        InvoiceLines = [
            SELECT Id, Quantity__c, UnitPrice__c, Product__r.ProductName FROM Invoice_Line__c
            WHERE Invoice1__c = :invoice.Id
        ];
    }
}