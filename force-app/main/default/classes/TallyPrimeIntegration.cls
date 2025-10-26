public class TallyPrimeIntegration {
    private static final String LEDGER_API_URL = 'https://api.excel2tally.in/api/User/LedgerMaster';
    private static final String SALES_API_URL = 'https://api.excel2tally.in/api/User/SalesWithInventory';
    private static final String TALLY_API_KEY = 'live_5d9ebf458a054f76bae391963e38ff05';
    private static final String COMPANY_NAME = 'Miki Wire Works Pvt. Ltd.';
    private static final String TALLY_VERSION = '3';

    // Push Account as Ledger to TallyPrime (Async)
    @future(callout=true)
    public static void pushAccountLedgerToTallyAsync(Id accountId) {
        System.debug('⏳ Async Ledger Push started for Account ID: ' + accountId);
        pushAccountLedgerToTally(accountId);
    }

    public static void pushAccountLedgerToTally(Id accountId) {
        System.debug('🔁 pushAccountLedgerToTally called for: ' + accountId);

        Account acc = [
            SELECT Id, Name, BillingStreet, BillingCity, BillingState, BillingPostalCode, 
                   Phone, GSTIN__c, State__c 
            FROM Account 
            WHERE Id = :accountId 
            LIMIT 1
        ];
        System.debug('✅ Account fetched: ' + acc);

        List<String> addressParts = new List<String>{
            acc.BillingStreet != null ? acc.BillingStreet : '',
            acc.BillingCity != null ? acc.BillingCity : '',
            acc.BillingState != null ? acc.BillingState : '',
            acc.BillingPostalCode != null ? acc.BillingPostalCode : ''
        };

        while (addressParts.size() < 4) {
            addressParts.add('');
        }

        Map<String, Object> ledgerBody = new Map<String, Object>{
            'Ledger Name' => acc.Name,
            'Alias1' => '',
            'Alias2' => '',
            'Alias3' => '',
            'Alias4' => '',
            'Group Name' => 'Sundry Debtors',
            'Credit Period' => 30,
            'Address Line 1' => addressParts[0],
            'Address Line 2' => addressParts[1],
            'Address Line 3' => addressParts[2],
            'Address Line 4' => addressParts[3],
            'Country' => 'India',
            'State' => acc.State__c != null ? acc.State__c : 'Maharashtra',
            'Pincode' => acc.BillingPostalCode,
            'Contact Person' => acc.Name,
            'Phone No' => acc.Phone,
            'Mobile No' => acc.Phone,
            'Fax No' => '',
            'Email CC' => '',
            'Website' => '',
            'GSTIN' => acc.GSTIN__c != null ? acc.GSTIN__c : '',
            'GST Reg Type' => 'Regular',
            'GST Application From' => '04-01-2024',
            'Service Tax No' => '',
            'VAT Tin No' => '',
            'CST No' => '',
            'VAT Reg Type' => 'Regular',
            'Opening Balance' => 0,
            'Dr / Cr' => 'Dr',
            'Bill Name' => '',
            'Bill Date' => '03-31-2017'
        };

        Map<String, Object> requestBody = new Map<String, Object>{
            'body' => new List<Object>{ ledgerBody }
        };

        String jsonBody = JSON.serializePretty(requestBody);
        System.debug('📦 Prepared JSON Payload:\n' + jsonBody);

        sendLedgerToTally(jsonBody);
    }

    // Push Invoice as Sales Voucher to TallyPrime (Async)
    @future(callout=true)
    public static void pushInvoiceToTallyAsync(Id invoiceId) {
        System.debug('⏳ Async Invoice Push started for Invoice ID: ' + invoiceId);
        pushInvoiceToTally(invoiceId);
    }

    public static void pushInvoiceToTally(Id invoiceId) {
        System.debug('🔁 pushInvoiceToTally called for: ' + invoiceId);

        Invoice__c inv = [
            SELECT Id, Name, Invoice_Name__c, BillingAccount__r.Name, BillingAccount__r.GSTIN__c,
                   BillingAccount__r.State__c, BillingAccount__r.BillingStreet, BillingAccount__r.BillingCity,
                   BillingAccount__r.BillingState, BillingAccount__r.BillingPostalCode, TotalAmount__c,
                   CreatedDate, Order__r.Name,
                   (SELECT Product2__r.Name, Quantity__c, UnitPrice__c, HSN_Code__c, Tax_Rate__c, TotalPrice__c
                    FROM InvoiceLines__r)
            FROM Invoice__c
            WHERE Id = :invoiceId
            LIMIT 1
        ];
        System.debug('✅ Invoice fetched: ' + inv);

        List<Map<String, Object>> voucherBodies = new List<Map<String, Object>>();
        Decimal totalCGST = 0;
        Decimal totalSGST = 0;

        if (!inv.InvoiceLines__r.isEmpty()) {
            for (Invoice_Line__c item : inv.InvoiceLines__r) {
                Decimal itemAmount = item.Quantity__c * item.UnitPrice__c;
                Decimal taxAmount = itemAmount * (item.Tax_Rate__c != null ? item.Tax_Rate__c / 100 : 0.18) / 2;

                Map<String, Object> voucherBody = new Map<String, Object>{
                    'Invoice Date' => inv.CreatedDate != null ? inv.CreatedDate.format('MM-dd-yyyy') : DateTime.now().format('MM-dd-yyyy'),
                    'Invoice No' => inv.Name,
                    'Bill Ref No' => inv.Order__r.Name != null ? inv.Order__r.Name : 'ORD-' + inv.Name,
                    'Voucher Type' => 'Sales',
                    'Customer Name' => inv.BillingAccount__r.Name,
                    'Address 1' => inv.BillingAccount__r.BillingStreet != null ? inv.BillingAccount__r.BillingStreet : '',
                    'Address 2' => inv.BillingAccount__r.BillingCity != null ? inv.BillingAccount__r.BillingCity : '',
                    'Address 3' => inv.BillingAccount__r.BillingState != null ? inv.BillingAccount__r.BillingState : '',
                    'State' => inv.BillingAccount__r.State__c != null ? inv.BillingAccount__r.State__c : 'Maharashtra',
                    'Place of Supply' => inv.BillingAccount__r.State__c != null ? inv.BillingAccount__r.State__c : 'Maharashtra',
                    'Country' => 'India',
                    'GSTIN/UIN' => inv.BillingAccount__r.GSTIN__c != null ? inv.BillingAccount__r.GSTIN__c : '',
                    'GST Registration Type' => 'Regular',
                    'Sales Ledger' => 'Sales Local @ 18%',
                    'Item Name' => item.Product2__r.Name,
                    'HSN Code' => item.HSN_Code__c != null ? item.HSN_Code__c : '88778877',
                    'QTY' => item.Quantity__c,
                    'UOM' => 'Pcs',
                    'Rate' => item.UnitPrice__c,
                    'Amount' => itemAmount,
                    'Tax Rate' => item.Tax_Rate__c != null ? item.Tax_Rate__c : 18,
                    'CGST Ledger' => 'CGST @ 9%',
                    'CGST Amount' => taxAmount.setScale(2),
                    'SGST Ledger' => 'SGST @ 9%',
                    'SGST Amount' => taxAmount.setScale(2),
                    'Narration' => 'Sales Invoice from Salesforce'
                };
                voucherBodies.add(voucherBody);
                totalCGST += taxAmount;
                totalSGST += taxAmount;
                System.debug('📦 Invoice Line Item processed: ' + voucherBody);
            }
        } else {
            System.debug('⚠️ No Invoice Line Items found, using default values');
            Map<String, Object> voucherBody = new Map<String, Object>{
                'Invoice Date' => inv.CreatedDate != null ? inv.CreatedDate.format('MM-dd-yyyy') : DateTime.now().format('MM-dd-yyyy'),
                'Invoice No' => inv.Name,
                'Bill Ref No' => inv.Order__r.Name != null ? inv.Order__r.Name : 'ORD-' + inv.Name,
                'Voucher Type' => 'Sales',
                'Customer Name' => inv.BillingAccount__r.Name,
                'Address 1' => inv.BillingAccount__r.BillingStreet != null ? inv.BillingAccount__r.BillingStreet : '',
                'Address 2' => inv.BillingAccount__r.BillingCity != null ? inv.BillingAccount__r.BillingCity : '',
                'Address 3' => inv.BillingAccount__r.BillingState != null ? inv.BillingAccount__r.BillingState : '',
                'State' => inv.BillingAccount__r.State__c != null ? inv.BillingAccount__r.State__c : 'Maharashtra',
                'Place of Supply' => inv.BillingAccount__r.State__c != null ? inv.BillingAccount__r.State__c : 'Maharashtra',
                'Country' => 'India',
                'GSTIN/UIN' => inv.BillingAccount__r.GSTIN__c != null ? inv.BillingAccount__r.GSTIN__c : '',
                'GST Registration Type' => 'Regular',
                'Sales Ledger' => 'Sales Local @ 18%',
                'Item Name' => 'Default Item',
                'HSN Code' => '88778877',
                'QTY' => 1,
                'UOM' => 'Pcs',
                'Rate' => inv.TotalAmount__c != null ? inv.TotalAmount__c : 0,
                'Amount' => inv.TotalAmount__c != null ? inv.TotalAmount__c : 0,
                'Tax Rate' => 18,
                'CGST Ledger' => 'CGST @ 9%',
                'CGST Amount' => (inv.TotalAmount__c != null ? inv.TotalAmount__c : 0) * 0.18 / 2,
                'SGST Ledger' => 'SGST @ 9%',
                'SGST Amount' => (inv.TotalAmount__c != null ? inv.TotalAmount__c : 0) * 0.18 / 2,
                'Narration' => 'Sales Invoice from Salesforce'
            };
            voucherBodies.add(voucherBody);
            totalCGST += (inv.TotalAmount__c != null ? inv.TotalAmount__c : 0) * 0.18 / 2;
            totalSGST += (inv.TotalAmount__c != null ? inv.TotalAmount__c : 0) * 0.18 / 2;
        }

        Map<String, Object> requestBody = new Map<String, Object>{
            'body' => voucherBodies
        };

        String jsonBody = JSON.serializePretty(requestBody);
        System.debug('📦 Prepared JSON Payload:\n' + jsonBody);

        sendInvoiceToTally(jsonBody);
        confirmDataReceipt(inv.Name);
    }

    // Send Ledger to TallyPrime
    private static void sendLedgerToTally(String jsonBody) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(LEDGER_API_URL);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('X-Auth-Key', TALLY_API_KEY);
        req.setHeader('Template-Key', '16');
        req.setHeader('CompanyName', COMPANY_NAME);
        req.setHeader('version', TALLY_VERSION);
        req.setBody(jsonBody);
        req.setTimeout(120000);

        System.debug('📤 Sending POST Request to Tally API');

        try {
            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug('📬 Response Status Code: ' + res.getStatusCode());
            System.debug('📬 Response Status: ' + res.getStatus());
            System.debug('📬 Response Body:\n' + res.getBody());

            if (res.getStatusCode() != 200) {
                logError('Tally API Error: ' + res.getBody());
            }
        } catch (Exception e) {
            logError('Tally Callout Exception: ' + e.getMessage());
        }
    }

    // Send Invoice to TallyPrime
    private static void sendInvoiceToTally(String jsonBody) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(SALES_API_URL);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('X-Auth-Key', TALLY_API_KEY);
        req.setHeader('Template-Key', '1');
        req.setHeader('CompanyName', COMPANY_NAME);
        req.setHeader('AddAutoMaster', '1');
        req.setHeader('Automasterids', '1,2,3,4,5,6,7,8,9');
        req.setHeader('version', TALLY_VERSION);
        req.setBody(jsonBody);
        req.setTimeout(120000);

        System.debug('📤 Sending POST Request to Tally API');

        try {
            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug('📬 Response Status Code: ' + res.getStatusCode());
            System.debug('📬 Response Status: ' + res.getStatus());
            System.debug('📬 Response Body:\n' + res.getBody());

            if (res.getStatusCode() != 200) {
                logError('Tally API Error: ' + res.getBody());
            }
        } catch (Exception e) {
            logError('Tally Callout Exception: ' + e.getMessage());
        }
    }

    // Confirm data receipt and delete from server
    private static void confirmDataReceipt(String invoiceNo) {
        System.debug('⏳ Starting confirmDataReceipt for Invoice: ' + invoiceNo);

        Map<String, Object> deleteData = new Map<String, Object>{
            'Template-Key' => '1',
            'IsFileReceived' => 'true',
            'CompanyName' => COMPANY_NAME
        };
        String jsonBody = JSON.serializePretty(deleteData);
        System.debug('📦 ApproveDownload JSON Payload:\n' + jsonBody);

        HttpRequest req = new HttpRequest();
        req.setEndpoint('https://api.excel2tally.in/api/User/ApproveDownload');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('X-Auth-Key', TALLY_API_KEY);
        req.setBody(jsonBody);
        req.setTimeout(120000);

        try {
            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug('📬 Response Status Code: ' + res.getStatusCode());
            System.debug('📬 Response Status: ' + res.getStatus());
            System.debug('📬 Response Body:\n' + res.getBody());

            if (res.getStatusCode() != 200) {
                logError('ApproveDownload Error for Invoice ' + invoiceNo + ': ' + res.getBody());
            }
        } catch (Exception e) {
            logError('ApproveDownload Exception for Invoice ' + invoiceNo + ': ' + e.getMessage());
        }
    }

    // Log errors to custom object
    private static void logError(String message) {
        System.debug('❌ Logging error: ' + message);
        insert new Tally_Integration_Log__c(
            Error_Message__c = message.left(255),
            Timestamp__c = Datetime.now()
        );
    }

    // Trigger handler for automation
    public static void handleRecordUpdates(List<SObject> records, String objectName) {
        System.debug('🔄 Starting handleRecordUpdates for ' + objectName + ' with ' + records.size() + ' records');
        for (SObject record : records) {
            System.debug('🔍 Processing record ID: ' + record.Id);
            if (objectName == 'Account') {
                pushAccountLedgerToTallyAsync(record.Id);
            } else if (objectName == 'Invoice__c') {
                pushInvoiceToTallyAsync(record.Id);
            }
        }
        System.debug('✅ Completed handleRecordUpdates for ' + objectName);
    }
}