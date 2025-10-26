public class InvoiceEmailJob implements Queueable, Database.AllowsCallouts {
    private List<Id> invoiceIds;
    private static String alutopLogoUrl = 'https://cdn.prod.website-files.com/636201971255d8665841da4d/63626ceab476672764288e50_logo.svg';

    public InvoiceEmailJob(List<Id> invoiceIds) {
        this.invoiceIds = invoiceIds;
    }

    public void execute(QueueableContext context) {
        List<Invoice__c> invoices = [
            SELECT Id, Invoice_Name__c, BillingAccount__c, Order__c, CurrencyIsoCode,
                   Order__r.Quote.Name,
                   Order__r.Quote.ContactId,
                   Order__r.Quote.Contact.Email,
                   Order__r.Quote.Contact.Name
            FROM Invoice__c
            WHERE Id IN :invoiceIds
        ];

        List<ContentVersion> versionsToInsert = new List<ContentVersion>();
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();

        for (Invoice__c inv : invoices) {
            if (inv.Order__r == null || inv.Order__r.Quote == null || inv.Order__r.Quote.ContactId == null) {
                System.debug('⚠️ Missing Contact or Quote on Invoice: ' + inv.Id);
                continue;
            }

            Contact c = inv.Order__r.Quote.Contact;

            // Generate PDF
            PageReference pdfPage = Page.InvoicePdfTemplate;
            pdfPage.getParameters().put('id', inv.Id);

            Blob pdfBlob;
            try {
                pdfBlob = pdfPage.getContentAsPDF();
            } catch (Exception e) {
                System.debug('❌ PDF Generation Failed: ' + e.getMessage());
                continue;
            }

            String fileName = 'Invoice_' + inv.Invoice_Name__c + '_' + DateTime.now().format('yyyyMMddHHmmss') + '.pdf';

            // Save PDF to Files
            ContentVersion cv = new ContentVersion(
                Title = fileName,
                PathOnClient = fileName,
                VersionData = pdfBlob
            );
            insert cv;

            ContentVersion insertedCV = [
                SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1
            ];

            links.add(new ContentDocumentLink(
                ContentDocumentId = insertedCV.ContentDocumentId,
                LinkedEntityId = inv.Id,
                ShareType = 'V',
                Visibility = 'AllUsers'
            ));

            // Email attachment
            Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
            attachment.setFileName(fileName);
            attachment.setBody(pdfBlob);
            attachment.setContentType('application/pdf');

            // Alutop email body
            String htmlBody = ''
            + '<div style="font-family:Arial, sans-serif; font-size:15px; color:#333; background-color:#f9f9f9; padding:30px;">'
            + '  <div style="max-width:600px; margin:0 auto; background:#ffffff; padding:30px; border:1px solid #ddd; border-radius:8px;">'
            + '    <div style="text-align:center; margin-bottom:30px;">'
            + '      <img src="' + alutopLogoUrl + '" style="max-height:60px;" alt="Alutop Logo" />'
            + '    </div>'
            + '    <p>Dear <strong>' + c.Name + '</strong>,</p>'
            + '    <p>Please find attached the invoice <strong>' + inv.Invoice_Name__c + '</strong> from <strong>Alutop</strong>.</p>'
            + '    <p>If you have any questions or require assistance, feel free to contact us:</p>'
            + '    <p style="margin-left:20px;">Phone: +91-80-28367401 / 02<br/>Email: <a href="mailto:info@alutop.in">info@alutop.in</a><br/>Address: P-26C, 10th Main, 3rd Stage, Peenya Industrial Estate, Bangalore 560058</p>'
            + '    <p style="margin-top:30px;">Best regards,<br/><strong>Alutop Team</strong></p>'
            + '  </div>'
            + '</div>';

            // Send email
            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(new String[] { c.Email });
            email.setSubject('🧾 Invoice – ' + inv.Invoice_Name__c);
            email.setHtmlBody(htmlBody);
            email.setFileAttachments(new Messaging.EmailFileAttachment[] { attachment });

            try {
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
                System.debug('📧 Sent invoice email to ' + c.Email);
            } catch (Exception e) {
                System.debug('❌ Error sending invoice email: ' + e.getMessage());
            }
        }

        // Link PDFs to invoices
        if (!links.isEmpty()) {
            try {
                insert links;
                System.debug('🔗 Linked PDFs to invoices');
            } catch (Exception e) {
                System.debug('❌ Error linking PDFs: ' + e.getMessage());
            }
        }
    }
}