public class MikiEmailService {

    
    public static void sendNewLeadEmailsMiki(List<Lead> leads) {
    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

    for (Lead l : leads) {
        String leadName = String.isNotBlank(l.FirstName) || String.isNotBlank(l.LastName)
            ? (l.FirstName + ' ' + l.LastName).trim()
            : l.Name;

        // 1. Email to Customer
// 1. Email to Customer
if (String.isNotBlank(l.Email)) {
    Messaging.SingleEmailMessage customerEmail = new Messaging.SingleEmailMessage();
    customerEmail.setToAddresses(new String[] { l.Email });
    customerEmail.setSubject('Thank You for Contacting Alutop');

    String formattedPartName = '';
    if (String.isNotBlank(l.Product_with_Quantity__c)) {
        formattedPartName = '• ' + l.Product_with_Quantity__c.replace('\n', '<br/>• ');
    }

    String htmlBody = ''
        + '<div style="font-family:Arial, sans-serif; font-size:15px; color:#333; background-color:#f9f9f9; padding:30px;">'
        + '  <div style="max-width:600px; margin:0 auto; background:#ffffff; padding:30px; border-radius:8px;">'
        + '    <div style="text-align:center; margin-bottom:30px;">'
        + '      <img src="https://cdn.prod.website-files.com/636201971255d8665841da4d/63626ceab476672764288e50_logo.svg" alt="Alutop" style="max-height:60px;" />'
        + '    </div>'
        + '    <p style="font-size:16px;">Dear <strong>' + leadName + '</strong>,</p>'
        + '    <p style="line-height:1.6;">Thank you for reaching out to <strong>Alutop</strong>.<br/>We have received your inquiry and our sales team will get back to you shortly.</p>'
        + '    <table style="margin-top:20px; border-collapse:collapse;">'
        + '      <tr><td style="padding:8px 10px;"><strong>Name:</strong></td><td>' + leadName + '</td></tr>'
        + '      <tr><td style="padding:8px 10px;"><strong>Email:</strong></td><td>' + l.Email + '</td></tr>'
        +      (String.isNotBlank(l.Company) ? '<tr><td style="padding:8px 10px;"><strong>Company:</strong></td><td>' + l.Company + '</td></tr>' : '')
        +      (String.isNotBlank(formattedPartName) ? '<tr><td style="padding:8px 10px;"><strong>Product(s):</strong></td><td>' + formattedPartName + '</td></tr>' : '')
        + '    </table>'
        + '    <p style="line-height:1.6; margin-top:20px;">For any queries, you can reach us at <strong>info@alutop.in</strong> or call +91-80-28367401 & 02.</p>'
        + '    <p style="margin-top:30px;">Regards,<br/><strong>Alutop Team</strong></p>'
        + '    <hr style="margin-top:20px; border:none; border-top:1px solid #ddd;" />'
        + '    <p style="font-size:12px; color:#888;">P-26C, 10th Main, 3rd Stage,<br/>Peenya Industrial Estate,<br/>Bangalore 560058, India</p>'
        + '  </div>'
        + '</div>';

    customerEmail.setHtmlBody(htmlBody);
    emails.add(customerEmail);
}

// 2. Email to Lead Owner
User owner = [SELECT Id, Email, Name FROM User WHERE Id = :l.OwnerId LIMIT 1];
if (String.isNotBlank(owner.Email)) {
    Messaging.SingleEmailMessage ownerEmail = new Messaging.SingleEmailMessage();
    ownerEmail.setToAddresses(new String[] { owner.Email });
    ownerEmail.setSubject('New Lead Assigned: ' + leadName);

    String formattedPartName = '';
    if (String.isNotBlank(l.Product_with_Quantity__c)) {
        formattedPartName = '• ' + l.Product_with_Quantity__c.replace('\n', '<br/>• ');
    }

    String ownerBody = ''
        + '<div style="font-family:Arial, sans-serif; font-size:15px; color:#333; background-color:#f9f9f9; padding:30px;">'
        + '  <div style="max-width:600px; margin:0 auto; background:#ffffff; padding:30px; border-radius:8px;">'
        + '    <div style="text-align:center; margin-bottom:30px;">'
        + '      <img src="https://cdn.prod.website-files.com/636201971255d8665841da4d/63626ceab476672764288e50_logo.svg" alt="Alutop" style="max-height:60px;" />'
        + '    </div>'
        + '    <p style="font-size:16px;">Hello <strong>' + owner.Name + '</strong>,</p>'
        + '    <p style="line-height:1.6;">A new lead has been assigned to you. Please review the lead details below.</p>'
        + '    <table style="margin-top:20px; border-collapse:collapse;">'
        + '      <tr><td style="padding:8px 10px;"><strong>Name:</strong></td><td>' + leadName + '</td></tr>'
        + '      <tr><td style="padding:8px 10px;"><strong>Email:</strong></td><td>' + l.Email + '</td></tr>'
        +      (String.isNotBlank(l.Company) ? '<tr><td style="padding:8px 10px;"><strong>Company:</strong></td><td>' + l.Company + '</td></tr>' : '')
        +      (String.isNotBlank(l.Phone) ? '<tr><td style="padding:8px 10px;"><strong>Phone:</strong></td><td>' + l.Phone + '</td></tr>' : '')
        +      (String.isNotBlank(formattedPartName) ? '<tr><td style="padding:8px 10px;"><strong>Product(s):</strong></td><td>' + formattedPartName + '</td></tr>' : '')
        + '    </table>'
        + '    <p style="margin-top:30px;">Regards,<br/><strong>Alutop Team</strong></p>'
        + '    <hr style="margin-top:20px; border:none; border-top:1px solid #ddd;" />'
        + '    <p style="font-size:12px; color:#888;">P-26C, 10th Main, 3rd Stage,<br/>Peenya Industrial Estate,<br/>Bangalore 560058, India</p>'
        + '  </div>'
        + '</div>';

    ownerEmail.setHtmlBody(ownerBody);
    emails.add(ownerEmail);
}

    
    }

    if (!emails.isEmpty()) {
        Messaging.sendEmail(emails);
    }
}

    
    public static void sendConvertedLeadEmailsMiki(List<Lead> leads) {
    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

  for (Lead l : leads) {
        if (String.isNotBlank(l.Email)) {
            String leadName = String.isNotBlank(l.FirstName) || String.isNotBlank(l.LastName)
                ? (l.FirstName + ' ' + l.LastName).trim()
                : l.Name;

            String formattedPartName = '';
            if (String.isNotBlank(l.Product_with_Quantity__c)) {
                formattedPartName = '• ' + l.Product_with_Quantity__c.replace('\n', '<br/>• ');
            }

            Messaging.SingleEmailMessage convertedEmail = new Messaging.SingleEmailMessage();
            convertedEmail.setToAddresses(new String[] { l.Email });
            convertedEmail.setSubject('Your Inquiry has been Converted into an Opportunity');

            String htmlBody = ''
                + '<div style="font-family:Arial, sans-serif; font-size:15px; color:#333; background-color:#f9f9f9; padding:30px;">'
                + '  <div style="max-width:600px; margin:0 auto; background:#ffffff; padding:30px; border-radius:8px;">'
                + '    <div style="text-align:center; margin-bottom:30px;">'
                + '      <img src="https://cdn.prod.website-files.com/636201971255d8665841da4d/63626ceab476672764288e50_logo.svg" alt="Alutop" style="max-height:60px;" />'
                + '    </div>'
                + '    <p style="font-size:16px;">Dear <strong>' + leadName + '</strong>,</p>'
                + '    <p style="line-height:1.6;">We’re excited to inform you that your inquiry has been moved forward and is now being handled as a formal sales opportunity by <strong>Alutop</strong>.</p>'
                + '    <table style="margin-top:20px; border-collapse:collapse;">'
                +      (String.isNotBlank(formattedPartName) ? '<tr><td style="padding:8px 10px;"><strong>Product(s):</strong></td><td>' + formattedPartName + '</td></tr>' : '')
                +      (String.isNotBlank(l.Company) ? '<tr><td style="padding:8px 10px;"><strong>Company:</strong></td><td>' + l.Company + '</td></tr>' : '')
                + '    </table>'
                + '    <p style="line-height:1.6; margin-top:20px;">Our team will reach out to you with further updates shortly.</p>'
                + '    <p>If you have any questions, you can reach us at <strong>info@alutop.in</strong> or call +91-80-28367401 & 02.</p>'
                + '    <p style="margin-top:30px;">Thank you,<br/><strong>Alutop Team</strong></p>'
                + '    <hr style="margin-top:20px; border:none; border-top:1px solid #ddd;" />'
                + '    <p style="font-size:12px; color:#888;">P-26C, 10th Main, 3rd Stage,<br/>Peenya Industrial Estate,<br/>Bangalore 560058, India</p>'
                + '  </div>'
                + '</div>';

            convertedEmail.setHtmlBody(htmlBody);
            emails.add(convertedEmail);
        }
    }

    if (!emails.isEmpty()) {
        Messaging.sendEmail(emails);
    }
}

    
    
    
}