public class OrderNetSuiteAction {
	@InvocableMethod(label = 'Send Order to NetSuite')
    public static void SendOrdertoNetSuite(List<Request> requestList){
        try{
            if(!requestList.isEmpty()){
                String OrdId = requestList[0].OrderId;
                Order ord = [
                    SELECT Id, Name, NetSuite_ID__c, Status, Order_Number_Custom__c, AccountId, Account.NetSuite_Id__c, Opportunity.Partner_Account__c, 
                    Opportunity.CloseDate, Opportunity.Partner_Account__r.NetSuite_Id__c, EffectiveDate, EndDate, Opportunity.Type, Memo__c, Opportunity.Name, OpportunityId, 
                    Opportunity.OwnerId, Opportunity.Owner.NetSuite_Id__c, PoNumber, Original_Order_Change_Order__r.Order_Number_Custom__c, Billing_Contact_Email__c, 
                    BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry, Account.Name, ShippingStreet, 
                    ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry, billing_frequency__c, 
                    (SELECT Id, UnitPrice, Product2Id, Product2.Name, Product2.NetSuite_Id__c, 
                     Rate__c, TCV_Price__c, Quantity, ServiceDate, EndDate, Address__c, Locations__r.Address__c FROM OrderItems WHERE Product2.Sellable__c=true)
                    FROM Order
                    WHERE Id=:OrdId Limit 1];
                
                OrderRequestWrapper objORW = buildOrderRequestBody(ord);
                if (objORW != null && objORW.requestBody != '') {
                    String requestBody = objORW.requestBody;
                    Map<Id, String> sObjtoUpdate =  objORW.objectsToUpdate;
                    Endpoint_NS__mdt endpoint = Endpoint_NS__mdt.getInstance('Order'); 
                    NetSuite_Request request = new NetSuite_Request();
                    HttpResponse response = request.setEndpoint(endpoint)
                        .setMethod('POST') 
                        .setBody(requestBody)
                        .setHeader('Accept', '*/*')
                        .setTimeout(60000) 
                        .send();
                    String endpointURL = request.getEndpoint();
                    Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
                    
                    if (response.getStatusCode() == 200) {
                        String netSuiteId = String.valueOf((Integer) responseMap.get('salesOrderId'));
                        Map<Id, String> mapIdwithNetsuiteId = new Map<Id, String>();
                        mapIdwithNetsuiteId.put(ord.Id, netSuiteId);
                        System.enqueueJob(new NetSuiteIdUpdateQueueable(mapIdwithNetsuiteId));
                        NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, response.getBody(), response.getStatusCode(), '', true, 'Success', 'No', 'NetSuite Integration', ord.Id);
                    } else {
                        String error = (String) responseMap.get('error');
                        ord.NetSuite_Error__c = error;
                        NileIntegrationLog.logIntegration('POST', endpointURL, requestBody, response.getBody(), response.getStatusCode(), error, false, 'Processing Error', 'Yes', 'NetSuite Integration', ord.Id);                
                        update ord;
                    }
                    if(!sObjtoUpdate.isEmpty()){
                        System.enqueueJob(new NetSuiteIdUpdateQueueable(sObjtoUpdate));
                    }
                    if(!objORW.integrationLog.isEmpty()){
                        insert objORW.integrationLog;
                    } 
                }
            }
        }catch(Exception e){
            NileException.logException(e);
        }
    }
    
    public static OrderRequestWrapper buildOrderRequestBody(Order objOrder) {
        try { 
            OrderRequestWrapper objORW = new OrderRequestWrapper();
            Map<Id, String> objMapping = new Map<Id, String>();
            String requestBody = '{ ';
            
            requestBody += '"headerFields":{';
            
            requestBody += '"externalid":"' + objOrder.Id + '",';
            requestBody += '"tranid":"' + objOrder.Order_Number_Custom__c + '",';
            requestBody += '"entity":"' + objOrder.Account.NetSuite_ID__c + '",';
            if (objOrder.Opportunity != null && objOrder.Opportunity.Partner_Account__c != null) {
                String cusNetSuiteId = objOrder.Opportunity.Partner_Account__r.NetSuite_Id__c;
                if(String.isBlank(cusNetSuiteId)){
                    String externalId = objOrder.Opportunity.Partner_Account__c;
                    NetSuiteIntegrationUtil.NetSuiteApiCallResult nACR = NetSuiteIntegrationUtil.getNetSuiteCustomerId(externalId);
                	String internalId = nACR.netSuiteId;
                    if(nACR.integrationLog != null){
                        objORW.integrationLog.add(nACR.integrationLog);
                        system.debug(objORW.integrationLog+'=======');
                    }
                    if(!String.isBlank(internalId)){
                        cusNetSuiteId = internalId;
                        objMapping.put(externalId, cusNetSuiteId);
                    } else {
                        if(!objORW.integrationLog.isEmpty()){
                            insert objORW.integrationLog;
                        }
                        throw new System.CalloutException('Partner Account NetSuite ID is missing. Unable to send Order to NetSuite.');
                    }
                    
                }
                 
                requestBody += '"custbody_nile_partner":"' + cusNetSuiteId + '",';
                //requestBody += '"custbody_nile_partner":"' + objOrder.Opportunity.Partner_Account__c + '",';
            }
            requestBody += '"trandate":"' + formatDate(objOrder.Opportunity.CloseDate) + '",';
            requestBody += '"startdate":"' + formatDate(objOrder.EffectiveDate) + '",';
            requestBody += '"custbody_nile_sf_contractstartdate":"' + formatDate(objOrder.EffectiveDate) + '",';
            requestBody += '"custbody_nile_sf_contractenddate":"' + formatDate(objOrder.EndDate) + '",';
            requestBody += '"custbody_sf_order_type":"' + mapOpportunityTypeValue(objOrder.Opportunity.Type) + '",';
            
            requestBody += '"memo":"' + objOrder.Memo__c + '",';
            requestBody += '"custbody_opportunity_name":"' + objOrder.Opportunity.Name + '",';
            requestBody += '"custbody_nile_sf_opp":"' + objOrder.OpportunityId + '",';
            //requestBody += '"salesrep":"' + objOrder.Opportunity.Owner.NetSuite_Id__c + '",';
            
            String salesrepId = objOrder.Opportunity.Owner.NetSuite_Id__c;
            if (String.isBlank(salesrepId)) {
                String externalId = objOrder.Opportunity.Owner.Id; 
                NetSuiteIntegrationUtil.NetSuiteApiCallResult nACR = NetSuiteIntegrationUtil.getNetSuiteEmployeeId(externalId); 
                String internalId = nACR.netSuiteId;
                if(nACR.integrationLog != null){
                    objORW.integrationLog.add(nACR.integrationLog);
                }
                if(!String.isBlank(internalId)){
                    salesrepId = internalId;
                    objMapping.put(externalId, salesrepId);
                } else {
                    if(!objORW.integrationLog.isEmpty()){
                        insert objORW.integrationLog;
                    }
                    throw new System.CalloutException('Employee NetSuite ID is missing. Unable to send Order to NetSuite.');
                }
            }
            requestBody += '"salesrep":"' + salesrepId + '",';
            
            requestBody += '"otherrefnum":"' + objOrder.PoNumber + '",';
            
            requestBody += '"custbody_prev_sale_order":"' + objOrder.Original_Order_Change_Order__r.Order_Number_Custom__c + '",';
            
            requestBody += '"tobeEmailed":"' + objOrder.Billing_Contact_Email__c + '",';
            
            requestBody += '"billingAddress": {';
            requestBody += '"addr1":"' + objOrder.BillingStreet + '",';
            //requestBody += '"addr2":"' + objOrder.Id + '",';
            requestBody += '"city":"' + objOrder.BillingCity + '",';
            requestBody += '"state":"' + objOrder.BillingState + '",';
            requestBody += '"zip":"' + objOrder.BillingPostalCode + '",';
            requestBody += '"country":"' + objOrder.BillingCountry + '",';
            requestBody += '"addressee":"' + objOrder.Account.Name + '"';
            requestBody += '},';
            
            requestBody += '"shippingAddress": {';
            requestBody += '"addressee":"' + objOrder.Account.Name + '",';
            requestBody += '"addr1":"' + objOrder.ShippingStreet + '",';
            //requestBody += '"addr2":"' + objOrder.Id + '",';
            requestBody += '"city":"' + objOrder.ShippingCity + '",';
            requestBody += '"state":"' + objOrder.ShippingState + '",';
            requestBody += '"zip":"' + objOrder.ShippingPostalCode + '",';
            requestBody += '"country":"' + objOrder.ShippingCountry + '"';
            requestBody += '},';
            
            requestBody += '"custbody_recurring_frequency":"' + mapRecurrenceFrequencyValue(objOrder.billing_frequency__c) + '"';
            //requestBody += '"internalid":"' + objOrder.Id + '"';
            
            requestBody += '},';
            //requestBody += '"custbody_nile_sf_orderamt":"' + objOrder.Id + '",';
            
            requestBody += '"lineItems":[';
            for (Integer j = 0; j < objOrder.OrderItems.size(); j++) {
                OrderItem Item = objOrder.OrderItems[j];
                requestBody += '{';
                
                String itemNetSuiteId = Item.Product2.NetSuite_Id__c;
                if (String.isBlank(itemNetSuiteId)) {
                    String externalId = Item.Product2Id;
                    NetSuiteIntegrationUtil.NetSuiteApiCallResult nACR = NetSuiteIntegrationUtil.getNetSuiteProductId(externalId);  
                    String internalId = nACR.netSuiteId;
                    
                    if(nACR.integrationLog != null){
                        objORW.integrationLog.add(nACR.integrationLog);
                    }
                    if(!String.isBlank(internalId)){
                        itemNetSuiteId = internalId;
                        objMapping.put(externalId, itemNetSuiteId);
                    } else {
                        if(!objORW.integrationLog.isEmpty()){
                            insert objORW.integrationLog;
                        }
                        throw new System.CalloutException('Product NetSuite ID is missing. Unable to send Order to NetSuite.');
                    }
                    
                }
                requestBody += '"item":"' + itemNetSuiteId + '",';
                requestBody += '"custcol_nile_sf_listprice":' + Item.Rate__c + ',';
                requestBody += '"rate":"' + Item.UnitPrice + '",';
                requestBody += '"amount":' + Item.TCV_Price__c + ',';
                requestBody += '"quantity":"' + Item.Quantity + '",';
                requestBody += '"custcol_nile_sf_location":"' + Item.Locations__r.Address__c + '",';
                requestBody += '"custcol_rsm_rev_start_date":"' + Item.ServiceDate + '",';
                requestBody += '"custcol_rsm_rev_end_date":"' + Item.EndDate + '",';
                requestBody += '"custcol_nile_sf_id":"' + Item.Id + '",';
                requestBody += '"custcol_nile_sf_servicedate":"' + Item.ServiceDate + '",';
                requestBody += '"custcol_nile_sf_enddate":"' + Item.EndDate + '",';
                requestBody += '"custcol_nile_cust_ship_to":' + (Item.Locations__r.Address__c != null ? JSON.serialize(mapAddresstoJSON(Item.Locations__r.Address__c)) : '""');
                requestBody += '}';
                if (j < objOrder.OrderItems.size() - 1) requestBody += ','; 
            }

            requestBody += ']';
            
            requestBody += '}'; // close main JSON
            objORW.requestBody = requestBody;
            objORW.objectsToUpdate = objMapping;
            return objORW;
        } catch (Exception e) {
            System.debug('Error in Order and Line Item JSON creation: ' + e.getMessage());
            NileException.logException(e);
            return null;
        }
    }
    
    public static String formatDate(Date inputDate) {
        try{            
            String yearStr = String.valueOf(inputDate.year());
            String monthStr = inputDate.month() < 10 ? '0' + inputDate.month() : String.valueOf(inputDate.month());
            String dayStr = inputDate.day() < 10 ? '0' + inputDate.day() : String.valueOf(inputDate.day());
            
            return yearStr + '-' + monthStr + '-' + dayStr;
        } catch (Exception e) {
            NileException.logException(e);
            return '';
        }
    }
	
    public static String mapRecurrenceFrequencyValue(String BillingFrequency) {
        try{
            List<Netsuite_Field_Mapping__mdt> mappings = [SELECT SFDC_Picklist_Value__c, Netsuite_Picklist_Value__c FROM Netsuite_Field_Mapping__mdt WHERE SFDC_Field_API_Name__c = 'billing_frequency__c'];
            
            // Convert to a map for quick lookup
            Map<String, String> freqMap = new Map<String, String>();
            for (Netsuite_Field_Mapping__mdt record : mappings) {
                freqMap.put(record.SFDC_Picklist_Value__c, record.Netsuite_Picklist_Value__c);
            }
            return freqMap.containsKey(billingFrequency) ? freqMap.get(billingFrequency) : '';
        } catch (Exception e) {
            NileException.logException(e);
            return '';
        }
    }
    
    public static String mapOpportunityTypeValue(String oppType) {
        try{
            List<Netsuite_Field_Mapping__mdt> mappings = [SELECT SFDC_Picklist_Value__c, Netsuite_Picklist_Value__c FROM Netsuite_Field_Mapping__mdt WHERE SFDC_Field_API_Name__c = 'Type'];
            
            // Convert to a map for quick lookup
            Map<String, String> typeMap = new Map<String, String>();
            for (Netsuite_Field_Mapping__mdt record : mappings) {
                typeMap.put(record.SFDC_Picklist_Value__c, record.Netsuite_Picklist_Value__c);
            }
            return typeMap.containsKey(oppType) ? typeMap.get(oppType) : '';
        } catch (Exception e) {
            NileException.logException(e);
            return '';
        }
    }
    
    public static Map<String, Object> mapAddresstoJSON(System.Address addr) {
        try{
            Map<String, Object> addressMap = new Map<String, Object>{
                'country'         => addr.getCountry(),
                    'city'            => addr.getCity(),
                    'countryCode'     => addr.getCountryCode(),
                    'street'          => addr.getStreet(),
                    'latitude'        => addr.getLatitude(),
                    'postalCode'      => addr.getPostalCode(),
                    'geocodeAccuracy' => addr.getGeocodeAccuracy(),
                    'stateCode'       => addr.getStateCode(),
                    'state'           => addr.getState(),
                    'longitude'       => addr.getLongitude()
                    };
                        return addressMap; 
        } catch (Exception e) {
            NileException.logException(e);
            return null;
        }
    }
        
    public class OrderRequestWrapper {
        public String requestBody;
        public Map<Id, String> objectsToUpdate;
        public List<Nile_Integration_Log__c> integrationLog;
        
        public OrderRequestWrapper() {
            this.requestBody = '';
            this.objectsToUpdate = new Map<Id, String>();
            this.integrationLog = new List<Nile_Integration_Log__c>();
        }
    }
    
     public class Request
     { 
        @InvocableVariable(label = 'Order Id' required = true)
        public String OrderId;
    }
}