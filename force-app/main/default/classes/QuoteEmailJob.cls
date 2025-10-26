public class QuoteEmailJob implements Queueable, Database.AllowsCallouts {
    private List<Id> quoteIds;
public static String alutopLogoUrl = 'https://cdn.prod.website-files.com/636201971255d8665841da4d/63626ceab476672764288e50_logo.svg';

    public QuoteEmailJob(List<Id> quoteIds) {
        this.quoteIds = quoteIds;
    }

public void execute(QueueableContext context) {
    System.debug('🔄 QuoteEmailJob Started for Quote Ids: ' + quoteIds);

    List<Quote> quotes = [SELECT Id, Name, Status, Opportunity.Name, Opportunity.Account.Name,
                                 Opportunity.Primary_Contact__r.FirstName,
                                 Opportunity.Primary_Contact__r.LastName,
                                 Opportunity.Primary_Contact__r.Email,
                                 Opportunity.Primary_Contact__r.Phone
                          FROM Quote
                          WHERE Id IN :quoteIds];

    List<Quote> quotesToUpdate = new List<Quote>();
    List<ContentVersion> versionsToInsert = new List<ContentVersion>();
    Map<Id, Blob> quotePdfMap = new Map<Id, Blob>(); // Map Quote Id → PDF Blob

    for (Quote q : quotes) {
        if (q.Opportunity.Primary_Contact__r == null || String.isBlank(q.Opportunity.Primary_Contact__r.Email)) {
            System.debug('⚠️ Missing contact info for Quote: ' + q.Id);
            continue;
        }

        String contactName = (q.Opportunity.Primary_Contact__r.FirstName + ' ' + q.Opportunity.Primary_Contact__r.LastName).trim();
        Blob pdfBlob;

        // Generate PDF
        try {
            PageReference pdfPage = new PageReference('/apex/QuotePdfTemplate?id=' + q.Id);
            pdfPage.setRedirect(true);
            pdfBlob = pdfPage.getContentAsPDF();
            System.debug('✅ PDF generated for Quote: ' + q.Id);

            // Save PDF as ContentVersion
            ContentVersion cv = new ContentVersion(
                Title = q.Name + '_Quote',
                PathOnClient = q.Name + '_Quote.pdf',
                VersionData = pdfBlob
            );
            versionsToInsert.add(cv);
            quotePdfMap.put(q.Id, pdfBlob);

        } catch (Exception e) {
            System.debug('❌ PDF generation failed for Quote: ' + q.Id + ' - ' + e.getMessage());
            continue;
        }

        // Send Email with PDF attachment
        try {
            Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
            attachment.setFileName(q.Name + '_Quote.pdf');
            attachment.setBody(pdfBlob);
            attachment.setContentType('application/pdf');

            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(new String[]{ q.Opportunity.Primary_Contact__r.Email });
            email.setSubject('Approved Quote – ' + q.Name);
            email.setHtmlBody(getQuoteEmailBody(contactName, q));
            email.setFileAttachments(new Messaging.EmailFileAttachment[]{ attachment });

            Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ email });
            System.debug('📧 Email sent to ' + q.Opportunity.Primary_Contact__r.Email + ' for Quote: ' + q.Id);
        } catch (Exception e) {
            System.debug('❌ Error sending email for Quote: ' + q.Id + ' - ' + e.getMessage());
            continue;
        }

        // Mark Quote as Presented
        q.Status = 'Presented';
        quotesToUpdate.add(q);
    }

    // Insert ContentVersions and link to Quotes
    if (!versionsToInsert.isEmpty()) {
        insert versionsToInsert;

        // Query the inserted ContentVersions to get ContentDocumentId
        List<ContentDocument> contentDocs = [SELECT Id, LatestPublishedVersionId 
                                             FROM ContentDocument 
                                             WHERE LatestPublishedVersionId IN :versionsToInsert];

        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        for (ContentDocument cd : contentDocs) {
            // Find related Quote
            for (Quote q : quotes) {
                if (quotePdfMap.containsKey(q.Id)) {
                    links.add(new ContentDocumentLink(
                        ContentDocumentId = cd.Id,
                        LinkedEntityId = q.Id,
                        ShareType = 'V',
                        Visibility = 'AllUsers'
                    ));
                    break;
                }
            }
        }
        insert links;
        System.debug('🔗 PDFs linked to Quotes in Files');
    }

    // Update Quote statuses
    if (!quotesToUpdate.isEmpty()) {
        try {
            update quotesToUpdate;
            System.debug('🔁 Updated Quote statuses to Presented.');
        } catch (Exception e) {
            System.debug('❌ Error updating Quote status: ' + e.getMessage());
        }
    }
}

    
    public static void sendQuoteAcceptedEmail(Quote q, Order ord) {
    try {
        if (q == null || ord == null) return;

        // Fetch full contact info
        q = [
            SELECT Id, Name,
                   Opportunity.Primary_Contact__r.FirstName,
                   Opportunity.Primary_Contact__r.LastName,
                   Opportunity.Primary_Contact__r.Email
            FROM Quote
            WHERE Id = :q.Id
            LIMIT 1
        ];

        String contactName = (q.Opportunity.Primary_Contact__r.FirstName + ' ' +
                              q.Opportunity.Primary_Contact__r.LastName).trim();
        String emailBody = getQuoteAcceptedEmailBody(contactName, q, ord);

        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[]{ q.Opportunity.Primary_Contact__r.Email });
        email.setSubject('Quote Accepted – ' + q.Name);
        email.setHtmlBody(emailBody);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ email });
        System.debug('📧 Quote accepted email sent to ' + q.Opportunity.Primary_Contact__r.Email);
    } catch (Exception e) {
        System.debug('❌ Failed to send quote accepted email: ' + e.getMessage());
    }
}
public static void sendQuoteRejectedEmail(Quote q) {
    try {
        if (q == null) return;

        // Fetch full Quote details with Contact info
        q = [
            SELECT Id, Name, Opportunity.Name, Opportunity.Account.Name,
                   Opportunity.Primary_Contact__r.FirstName,
                   Opportunity.Primary_Contact__r.LastName,
                   Opportunity.Primary_Contact__r.Email
            FROM Quote
            WHERE Id = :q.Id
            LIMIT 1
        ];

        if (q.Opportunity.Primary_Contact__r == null ||
            String.isBlank(q.Opportunity.Primary_Contact__r.Email)) {
            System.debug('⚠️ No contact email available for rejected quote: ' + q.Id);
            return;
        }

        String contactName = (q.Opportunity.Primary_Contact__r.FirstName + ' ' +
                              q.Opportunity.Primary_Contact__r.LastName).trim();
        String emailBody = getQuoteRejectedEmailBody(contactName, q);

        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[]{ q.Opportunity.Primary_Contact__r.Email });
        email.setSubject('Quote Rejected – ' + q.Name);
        email.setHtmlBody(emailBody);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ email });
        System.debug('📧 Quote rejected email sent to ' + q.Opportunity.Primary_Contact__r.Email);
    } catch (Exception e) {
        System.debug('❌ Failed to send rejected quote email: ' + e.getMessage());
    }
}

    // ----------------------------
    // Email Body Templates – SETAR
    // ----------------------------

public static String getQuoteEmailBody(String contactName, Quote q) {
    return ''
    + '<div style="font-family:Arial,sans-serif;font-size:15px;color:#333;background-color:#f9f9f9;padding:30px;">'
    + '  <div style="max-width:600px;margin:0 auto;background:#fff;padding:30px;border-radius:8px;border:1px solid #ddd;">'
    + '    <div style="text-align:center;margin-bottom:30px;">'
    + '      <img src="' + alutopLogoUrl + '" alt="Alutop Logo" style="max-height:60px;display:block;margin:0 auto;" />'
    + '    </div>'
    + '    <p>Dear <strong>' + contactName + '</strong>,</p>'
    + '    <p>Thank you for your interest in <strong>Alutop</strong>.<br/>Please find the approved quote attached for your reference.</p>'
    + '    <div style="margin:20px 0;padding:15px;background:#f4f6f8;border-left:4px solid #0A5275;">'
    + '      <p><strong>Quote:</strong> ' + q.Name + '</p>'
    + '      <p><strong>Opportunity:</strong> ' + q.Opportunity.Name + '</p>'
    + '      <p><strong>Account:</strong> ' + q.Opportunity.Account.Name + '</p>'
    + '    </div>'
    + '    <p>If you have any questions, feel free to contact us at:</p>'
    + '    <p>P-26C, 10th Main, 3rd Stage, Peenya Industrial Estate, Bangalore 560058<br/>'
    + '       +91-80-28367401 & 02<br/>'
    + '       <a href="mailto:info@alutop.in">info@alutop.in</a></p>'
    + '    <p style="margin-top:30px;">Best regards,<br/><strong>Alutop Team</strong></p>'
    + '  </div>'
    + '</div>';
}

public static String getQuoteAcceptedEmailBody(String contactName, Quote q, Order ord) {
    return ''
    + '<div style="font-family:Arial,sans-serif;font-size:15px;color:#333;background-color:#f9f9f9;padding:30px;">'
    + '  <div style="max-width:600px;margin:0 auto;background:#fff;padding:30px;border-radius:8px;border:1px solid #ddd;">'
    + '    <div style="text-align:center;margin-bottom:30px;">'
    + '      <img src="' + alutopLogoUrl + '" alt="Alutop Logo" style="max-height:60px;display:block;margin:0 auto;" />'
    + '    </div>'
    + '    <p>Dear <strong>' + contactName + '</strong>,</p>'
    + '    <p>Thank you for accepting the quote <strong>' + q.Name + '</strong>.<br/>Your order <strong>' + ord.Name + '</strong> has been successfully initiated.</p>'
    + '    <div style="margin:20px 0;padding:15px;background:#f4f6f8;border-left:4px solid #28a745;">'
    + '      <p><strong>Order:</strong> ' + ord.Name + '</p>'
    + '      <p><strong>Quote:</strong> ' + q.Name + '</p>'
    + '    </div>'
    + '    <p>Our team will contact you shortly for the next steps.</p>'
    + '    <p>For any questions, contact us at:<br/>'
    + '       P-26C, 10th Main, 3rd Stage, Peenya Industrial Estate, Bangalore 560058<br/>'
    + '       +91-80-28367401 & 02<br/>'
    + '       <a href="mailto:info@alutop.in">info@alutop.in</a></p>'
    + '    <p style="margin-top:30px;">Best regards,<br/><strong>Alutop Team</strong></p>'
    + '  </div>'
    + '</div>';
}

public static String getQuoteRejectedEmailBody(String contactName, Quote q) {
    return ''
    + '<div style="font-family:Arial,sans-serif;font-size:15px;color:#333;background-color:#f9f9f9;padding:30px;">'
    + '  <div style="max-width:600px;margin:0 auto;background:#fff;padding:30px;border-radius:8px;border:1px solid #ddd;">'
    + '    <div style="text-align:center;margin-bottom:30px;">'
    + '      <img src="' + alutopLogoUrl + '" alt="Alutop Logo" style="max-height:60px;display:block;margin:0 auto;" />'
    + '    </div>'
    + '    <p>Dear <strong>' + contactName + '</strong>,</p>'
    + '    <p>We acknowledge your decision to decline the quote <strong>' + q.Name + '</strong>.<br/>Thank you for considering <strong>Alutop</strong>.</p>'
    + '    <div style="margin:20px 0;padding:15px;background:#f4f6f8;border-left:4px solid #dc3545;">'
    + '      <p><strong>Quote:</strong> ' + q.Name + '</p>'
    + '      <p><strong>Opportunity:</strong> ' + q.Opportunity.Name + '</p>'
    + '      <p><strong>Account:</strong> ' + q.Opportunity.Account.Name + '</p>'
    + '    </div>'
    + '    <p>We hope to collaborate with you in the future.</p>'
    + '    <p>For any queries, reach us at:<br/>'
    + '       P-26C, 10th Main, 3rd Stage, Peenya Industrial Estate, Bangalore 560058<br/>'
    + '       +91-80-28367401 & 02<br/>'
    + '       <a href="mailto:info@alutop.in">info@alutop.in</a></p>'
    + '    <p style="margin-top:30px;">Warm regards,<br/><strong>Alutop Team</strong></p>'
    + '  </div>'
    + '</div>';
}


}