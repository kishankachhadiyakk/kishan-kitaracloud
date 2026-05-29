public class NetSuiteIntegrationUtil {
    @future(callout=true)
	public static void sendApiRequest(String requestBody, String accountId) {
        try{
            Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('BASE');
            NetSuite_Request request = new NetSuite_Request();
            HttpResponse response = request.setEndpoint(endpoint)
                .setMethod('POST')
                .setBody(requestBody)
                .setHeader('Accept', '*/*')
                .setTimeout(120000) 
                .send(); 
            Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            Account acc = new Account(Id=accountId);
            system.debug(resp+'====resp====');
            String endpointURL = request.getEndpoint();
            Boolean isSuccess = (Boolean)resp.get('success');
            if(response.getStatusCode() == 201 || response.getStatusCode() == 200 && isSuccess){
                Integer netSuiteId = (integer)resp.get('netsuiteId');
                Map<Id, String> mapIdwithNetsuiteId = new Map<Id, String>();
                mapIdwithNetsuiteId.put(accountId, String.valueof(netSuiteId));
                System.enqueueJob(new NetSuiteIdUpdateQueueable(mapIdwithNetsuiteId));
                //System.enqueueJob(new NetSuiteIdUpdateQueueable(accountId, String.valueof(netSuiteId)));
                NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', accountId);
            } else {
                String error = (String)resp.get('error');
                acc.NetSuite_Error__c = error;
                update acc;
                NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, response.getBody(), response.getStatusCode(), error, false, 'Processing Error', 'Yes', 'NetSuite Integration', accountId);
            }
        }catch(Exception e){
            NileException.logException(e);
        } 
    }
    
     @future(callout=true)
    public static void sendUpdateToNetSuite(String requestBody, String accountId) {
        try {
            Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('BASE'); 
            NetSuite_Request request = new NetSuite_Request();
            HttpResponse response = request.setEndpoint(endpoint)
                .setMethod('PUT') 
                .setBody(requestBody)
                .setHeader('Accept', '*/*')
                .setTimeout(120000) 
                .send();
            
            Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            System.debug('NetSuite Update Response: ' + resp);
            String endpointURL = request.getEndpoint();
            Account acc = new Account(Id=accountId);
            if (response.getStatusCode() == 200 || response.getStatusCode() == 204) {
                NileIntegrationLog.logIntegration('PUT', endpointURL, requestBody, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', accountId);
            } else {
                //error
                String error = (String)resp.get('error');
                acc.NetSuite_Error__c = error;
                update acc;
                NileIntegrationLog.logIntegration('PUT', endpointURL, requestBody, response.getBody(), response.getStatusCode(), error, false, 'Processing Error', 'Yes', 'NetSuite Integration', accountId);
            }
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
    
    public static NetSuiteApiCallResult getNetSuiteEmployeeId(String externalId) {
        try {
            // Set up the HTTP request
            Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('GetEmployee'); 
            NetSuite_Request request = new NetSuite_Request();
            HttpResponse response = request.setEndpoint(endpoint)
                .setMethod('GET') 
                .setQueryParam('externalId', externalId)
                .send();
            
            String endpointURL = request.getEndpoint();
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            Boolean isSuccess = (Boolean)responseMap.get('success');
            
            NetSuiteApiCallResult nACR = new NetSuiteApiCallResult();
            
            // Check if request was successful
            if (response.getStatusCode() == 200 && isSuccess) {
                // Parse the response to get the internal ID
                
                Map<String, Object> dataMap = (Map<String, Object>) responseMap.get('data');
                String netSuiteId = (String) dataMap.get('internalId');
                nACR.netSuiteId = netSuiteId;
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', externalId);
                return nACR;
            } else {
                String errorMessage = (String) responseMap.get('message');
                nACR.netSuiteId = '';
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), errorMessage, false, 'Processing Error', 'Yes', 'NetSuite Integration', externalId);
                return nACR; // Return empty on error
            }
        } catch (Exception e) {
            NileException.logException(e);
            return new NetSuiteApiCallResult(); // Return empty on exception
        }
    }
    
    public static NetSuiteApiCallResult getNetSuiteProductId(String externalId) {
        try {
            // Set up the HTTP request
            Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('GetProduct'); 
            NetSuite_Request request = new NetSuite_Request();
            HttpResponse response = request.setEndpoint(endpoint)
                .setMethod('GET') 
                .setQueryParam('externalid', externalId)
                .send();   
            
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            Boolean isSuccess = (Boolean)responseMap.get('success');
            String endpointURL = request.getEndpoint();
            
            NetSuiteApiCallResult nACR = new NetSuiteApiCallResult();
            
            // Check if request was successful
            if (response.getStatusCode() == 200 && isSuccess) {
                // Parse the response to get the internal ID
                Map<String, Object> itemsMap = (Map<String, Object>) responseMap.get('items');
                String netSuiteId = (String) itemsMap.get('id');
                nACR.netSuiteId = netSuiteId;
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', externalId);
                return nACR;
            } else {
                String errorMessage = (String) responseMap.get('message');
                nACR.netSuiteId = '';
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), errorMessage, false, 'Processing Error', 'Yes', 'NetSuite Integration', externalId);
                return nACR; // Return empty on error
            }
        } catch (Exception e) {
            NileException.logException(e);
            return new NetSuiteApiCallResult(); // Return empty on exception
        }
    }
    
    public static NetSuiteApiCallResult getNetSuiteCustomerId(String externalId) {
        try {
            // Set up the HTTP request
            Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('BASE'); 
            NetSuite_Request request = new NetSuite_Request();
            HttpResponse response = request.setEndpoint(endpoint)
                .setMethod('GET') 
                .setQueryParam('salesforceId', externalId)
                .send();   
            String endpointURL = request.getEndpoint();
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            Boolean isSuccess = (Boolean)responseMap.get('success');
            NetSuiteApiCallResult nACR = new NetSuiteApiCallResult();
            
            // Check if request was successful
            if (response.getStatusCode() == 200 && isSuccess) {
                // Parse the response to get the internal ID
                Map<String, Object> customerMap = (Map<String, Object>) responseMap.get('customer');
               system.debug(responseMap+'responseMap');
                system.debug(customerMap+'customerMap');
                String netSuiteId = (String) customerMap.get('id');
                nACR.netSuiteId = netSuiteId;
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', externalId);
                
                return nACR;
            } else {
                String errorMessage = (String) responseMap.get('message');
                nACR.netSuiteId = '';
                nACR.integrationLog = prepareIntegrationLog('GET', endpointURL, null, response.getBody(), response.getStatusCode(), errorMessage, false, 'Processing Error', 'Yes', 'NetSuite Integration', externalId);
                return nACR; // Return empty on error
            }
        } catch (Exception e) {
            NileException.logException(e);
            return new NetSuiteApiCallResult(); // Return empty on exception
        }
    }
    
    public static Nile_Integration_Log__c prepareIntegrationLog(
        String methodType,
        String endpointUrl,
        String requestBody,
        String responseBody,
        Integer statusCode,
        String errorMessage,
        Boolean isSuccess,
        String logType,
        String userActionNeeded,
        String systemName,
        String RelatedtoId	
    ) {
        Nile_Integration_Log__c logEntry = new Nile_Integration_Log__c();
        logEntry.Method_Type__c = methodType;
        logEntry.Endpoint_URL__c = endpointUrl;
        logEntry.Request_Body__c = requestBody;
        logEntry.Response_Body__c = responseBody;
        logEntry.Status_Code__c = statusCode;
        logEntry.Error_Message__c = errorMessage;
        logEntry.Timestamp__c = System.now();
        logEntry.User_Email__c = UserInfo.getUserEmail();
        logEntry.Success_Failure__c = isSuccess ? 'Success' : 'Failure';
        logEntry.Log_Type__c = logType;
        logEntry.User_Action_Needed__c = userActionNeeded;
        logEntry.System__c = systemName;
        logEntry.Related_To_Id__c = RelatedtoId;
        return logEntry;
    }
    
    //wrapper Class to hold result data from NetSuite GET API calls
    public class NetSuiteApiCallResult {
        public String netSuiteId;
        public Nile_Integration_Log__c integrationLog;
        
        public NetSuiteApiCallResult() {
            this.netSuiteId = '';
            this.integrationLog = null;
        }
    }
}