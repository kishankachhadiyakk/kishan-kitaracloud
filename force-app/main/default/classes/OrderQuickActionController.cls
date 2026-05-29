/**
 * @@
 * #APEX CLASS NAME       : OrderQuickActionController
 * #DESCRIPTION           : Controller class for Order quick action that generates a MuleSoft access token
 *                          and triggers asynchronous API processing for order integration.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public with sharing class OrderQuickActionController {
    @AuraEnabled
    public static String callMuleSoftAPI(Id orderId) {
        try {
            Http http = new Http();
            HttpRequest tokenReq = new HttpRequest();
            MuleSoft_Api__mdt mulesoftintegration = MuleSoft_Api__mdt.getInstance('UAT');
            
            tokenReq.setEndpoint(mulesoftintegration.EndPoint__c);
            tokenReq.setMethod('POST');
            tokenReq.setHeader('client_id', mulesoftintegration.Client_Id__c);
            tokenReq.setHeader('client_secret', mulesoftintegration.Client_Secret__c);
            tokenReq.setHeader('grant_type', 'client_credentials');
            tokenReq.setBody('');
            
            HttpResponse tokenRes = http.send(tokenReq);
            
            String endpointURL  = tokenReq.getEndpoint();
            String responseBody = tokenRes.getBody();
            Integer statusCode  = tokenRes.getStatusCode();
            
            if (statusCode == 200 || statusCode == 201) {
                
                NileIntegrationLog.logIntegration(
                    'POST',
                    endpointURL,
                    '',
                    responseBody,
                    statusCode,
                    '',
                    true,
                    'Success',
                    'No',
                    'Token Generation',
                    orderId
                );
                
                System.enqueueJob(new CMPAPICallQueueable(orderId));
                
                return 'Token generated successfully. Processing will continue in background.';
            }
            else {
                String errorMessage = '';
                
                Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
                if (result.containsKey('errors')) {
                    List<Object> errors = (List<Object>) result.get('errors');
                    if (!errors.isEmpty()) {
                        Map<String, Object> firstError = (Map<String, Object>) errors[0];
                        errorMessage = (String) firstError.get('message');
                    }
                }
                
                NileIntegrationLog.logIntegration(
                    'POST',
                    endpointURL,
                    '',
                    responseBody,
                    statusCode,
                    errorMessage,
                    false,
                    'Processing Error',
                    'Yes',
                    'Token Generation',
                    orderId
                );
                
                return 'Error while generating token: ' + errorMessage;
            }
            
        } catch (Exception e) {
            NileException.logException(e);
            return 'Exception: ' + e.getMessage();
        }
    }
}