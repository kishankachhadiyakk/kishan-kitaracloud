/**@@
#APEX CLASS NAME  : CMPIntegrationUtil
#DESCRIPTION      : This Apex class used to send API Request to  CMP Platform
@@**/
public class CMPIntegrationUtil {
    /**@@
        #Method Name   : sendApiRequest
        #DESCRIPTION   : This method is used to send API Request to  CMP Platform
        #Paramaters    : requestBody String, endpointURL String, orderId String, bearerToken String
        #Return Type   : null
    @@**/
    public static void sendApiRequest(String requestBody, String endpointURL, String orderId, String bearerToken) {
        try{
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpointURL);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + bearerToken);
            req.setBody(requestBody);
            Http http = new Http();
            HttpResponse res = http.send(req);
            if (res.getStatusCode() == 201 || res.getStatusCode() == 200) {
                NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, res.getBody(), res.getStatusCode(), '', true, 'Success', 'No', 'CMP Integration', orderId);
                System.enqueueJob(new CMPOrderUpdateJob(orderId));
            }  else {
                // Error responses
                Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> errors = (List<Object>) result.get('errors');
                String errorMessage = '';
                if (!errors.isEmpty()) {
                    Map<String, Object> firstError = (Map<String, Object>) errors[0];
                    errorMessage = (String) firstError.get('message'); 
                    Order orderUpdate = new Order(Id=orderId);
                    orderUpdate.CMP_Error__c = errorMessage;
                    update orderUpdate;
                }
                NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, res.getBody(), res.getStatusCode(), errorMessage, false, 'Processing Error', 'Yes', 'CMP Integration', orderId);
                System.debug('Error Status: ' + res.getStatusCode() + ', Body: ' + res.getBody());
            }
        }catch(Exception e){
            NileException.logException(e);
        } 
    }
}