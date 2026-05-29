/**@@
#APEX CLASS NAME  : CMPIntegrationAction
#DESCRIPTION      : This Apex class used to fetch values from flow and generate JSON Body
@@**/
public class CMPIntegrationAction {
    /**@@
        #Method Name   : SendOrdertoCMP
        #DESCRIPTION   : This method is used to fetch values from flow
        #Paramaters    : requestList List<Request>
        #Return Type   : null
    @@**/
    @InvocableMethod(label = 'Send Order to CMP Platform')
    public static void SendOrdertoCMP(List<Request> requestList){
        try{
            Flow_Settings__c flowSettings = Flow_Settings__c.getInstance();
            
            // Check if the custom setting exists and integration is not disabled
            if(flowSettings != null && flowSettings.Disable_CMP_Integration__c == false) {
                if(!requestList.isEmpty()){
                    String OrdId = requestList[0].OrderId;
                    String shippingCountry = requestList[0].shippingCountry;
                    CMP_Integration__mdt integrationCMP = CMP_Integration__mdt.getInstance('Default');
                    
                    String requestBody = buildOrderRequestBody(OrdId);
                    
                    if(shippingCountry == 'KSA'){
                        integrationCMP = CMP_Integration__mdt.getInstance('KSA');
                    }
                    String endpointURL = integrationCMP.Endpoint_URL__c;
                    String bearerToken = integrationCMP.Token__c;
                    CMPIntegrationUtil.sendApiRequest(requestBody, endpointURL, OrdId, bearerToken);         
                }
            }
        }catch(Exception e){
            NileException.logException(e);
        }      
    }
    
    /**@@
        #Method Name   : buildOrderRequestBody
        #DESCRIPTION   : This method is used to generate Request Body
        #Paramaters    : orderId String
        #Return Type   : String
    @@**/
    public static String buildOrderRequestBody(Id orderId) {
        try{
            Order order = [
                SELECT Id, OrderNumber, AccountId, Account.Name, Account.Tenant_Id__c, OwnerId, Owner.Name,
                EffectiveDate, EndDate, Billing_Frequency__c, Order_Number_Custom__c, SBQQ__Quote__r.Payment_Methods__c,
                SBQQ__PaymentTerm__c, SBQQ__Quote__r.PO_Number__c,Billing_Contact_Email__c,Billing_contact_phone__c,Billing_contact_name__c,
                BillingStreet, BillingCity, BillingState, BillingCountry, BillingPostalCode,End_user_contact_phone__c,End_user_contact_name__c,End_user_contact_email__c,
                ShippingStreet, ShippingCity, ShippingState, ShippingCountry, ShippingPostalCode
                FROM Order
                WHERE Id = :orderId
            ];
            List<OrderItem> allOrderItems = [SELECT Id, SBQQ__SubscriptionTerm__c, TCV_Price__c, ServiceDate, EndDate, Product2.ProductCode, Product2.Name, Quantity, SBQQ__RequiredBy__c, Locations__r.Floor__c,
                                             Locations__r.Address__Street__s, Locations__r.Address__City__s, Locations__r.Address__StateCode__s, Locations__r.Address__CountryCode__s, Locations__r.Address__PostalCode__s
                                             FROM OrderItem WHERE OrderId = :order.Id ];
            Time defaultTime = Time.newInstance(0, 0, 0, 0); // Midnight (00:00:00.000)
            DateTime effectivestart = DateTime.newInstance(order.EffectiveDate, defaultTime);
            String isoStringStart = effectivestart.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
            String isoStringEnd;
            if(order.Enddate != null){
                DateTime enddate = DateTime.newInstance(order.Enddate, defaultTime);
                isoStringEnd = enddate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
            }
            String requestBody = '{ ';
            requestBody += '"crmServiceOrderNo":"' + order.Order_Number_Custom__c + '",';
            requestBody += '"crmServiceOrderId":"' + order.Id + '",';
            requestBody += '"tenantId":"' + order.Account.Tenant_Id__c + '",';
            requestBody += '"nileNamespace":null,';
            requestBody += '"crmAccountId":"' + order.AccountId + '",';
            requestBody += '"crmAccountName":"' + order.Account.Name + '",';
            requestBody += '"crmSalesContact":"' + (order.Owner != null ? order.Owner.Name : '') + '",';
            requestBody += '"crmCustomerContactName":"' + order.End_user_contact_name__c + '",';
            requestBody += '"crmCustomerContactEmail":"' + order.End_user_contact_email__c + '",';
            requestBody += '"crmCustomerContactPhone":"' + order.End_user_contact_phone__c + '",';
            requestBody += '"orderStartDate":"' + isoStringStart + '",';
            if(isoStringEnd != ''){
                requestBody += '"orderEndDate":"' + isoStringEnd + '",';
            }
            requestBody += '"billingFrequency":"' + order.Billing_Frequency__c + '",';
            requestBody += '"paymentTerms":"' + order.SBQQ__PaymentTerm__c + '",';
            requestBody += '"customerPOno":"' + order.SBQQ__Quote__r.PO_Number__c + '",';
            requestBody += '"currency":"USD",';
            requestBody += '"payment_method":"' + order.SBQQ__Quote__r.Payment_Methods__c + '",';
            
            // Bill To Address 
            requestBody += '"billToAddress":{';
            requestBody += '"contactName":"' + order.Billing_contact_name__c + '",';
            requestBody += '"contactEmail":"' + order.Billing_Contact_Email__c + '",';
            requestBody += '"contactPhone":"' + order.Billing_contact_phone__c + '",';
            requestBody += '"address1":"' + order.BillingStreet + '",';
            requestBody += '"address2":null,';
            requestBody += '"city":"' + order.BillingCity + '",';
            requestBody += '"state":"' + order.BillingState + '",';
            requestBody += '"country":"' + order.BillingCountry + '",';
            requestBody += '"zip":"' + order.BillingPostalCode + '"';
            requestBody += '},';
            
            // Ship To Address
            requestBody += '"shipToAddress":{';
            requestBody += '"address1":"' + order.ShippingStreet + '",';
            requestBody += '"address2":null,';
            requestBody += '"city":"' + order.ShippingCity + '",';
            requestBody += '"state":"' + order.ShippingState + '",';
            requestBody += '"country":"' + order.ShippingCountry + '",';
            requestBody += '"zip":"' + order.ShippingPostalCode + '"';
            requestBody += '},';
            
            // Separate parent subscription items from BOM items
            Map<Id, List<OrderItem>> bomItemsByParentId = new Map<Id, List<OrderItem>>();
            List<OrderItem> subscriptionItems = new List<OrderItem>();
            
            for (OrderItem item : allOrderItems) {
                if (item.SBQQ__RequiredBy__c == null) {
                    // This is a parent subscription item
                    subscriptionItems.add(item);
                } else {
                    // This is a BOM item, add it to the parent's list
                    if (!bomItemsByParentId.containsKey(item.SBQQ__RequiredBy__c)) {
                        bomItemsByParentId.put(item.SBQQ__RequiredBy__c, new List<OrderItem>());
                    }
                    bomItemsByParentId.get(item.SBQQ__RequiredBy__c).add(item);
                }
            }
            
            // Subscription Items
            requestBody += '"subscriptionItems":[';
            
            for (Integer i = 0; i < subscriptionItems.size(); i++) {
                OrderItem item = subscriptionItems[i];
                List<OrderItem> bomItems = bomItemsByParentId.containsKey(item.Id) ? bomItemsByParentId.get(item.Id) : new List<OrderItem>();
                DateTime effectiveItemstart = DateTime.newInstance(item.ServiceDate, defaultTime);
                String isoStringItemStart = effectivestart.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
                String isoStringItemEnd;
                if(item.EndDate != null){
                    DateTime enddate = DateTime.newInstance(item.EndDate, defaultTime);
                    isoStringItemEnd = enddate.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
                }
                String sellableSKUSubString = item.Product2.Name;
                if(item.Product2.Name.length() > 37){
                    sellableSKUSubString = item.Product2.Name.substring(0, 36);
                }
               
                List<String> floorStrings = item.Locations__r.Floor__c != null ? item.Locations__r.Floor__c.split(',') : new List<String>();
                List<Object> floorValues = new List<Object>();
                
                for (String floor : floorStrings) {
                    String trimmed = floor.trim();
                    if (trimmed.equalsIgnoreCase('ALL')) {
                        floorValues.add('ALL');
                    } else { 
                        floorValues.add(trimmed);
                    }
                }
                
                String floorNumbersJson = JSON.serialize(floorValues);

                
                requestBody += '{';
                requestBody += '"crmServiceOrderLineId":"' + item.Id + '",';
                requestBody += '"hasBomItems":' + String.valueOf(!bomItems.isEmpty()) + ',';
                requestBody += '"sellableSKUName":"' + item.Product2.Name + '",';
                requestBody += '"sellableSKUcode":"' + item.Product2.ProductCode + '",';
                requestBody += '"quantity":' + item.Quantity + ',';
                requestBody += '"totalContractValue":' + item.TCV_Price__c + ',';
                requestBody += '"contractTerm":' + item.SBQQ__SubscriptionTerm__c + ',';
                requestBody += '"startDate":"' + isoStringItemStart + '",';
                requestBody += '"endDate":"' + isoStringItemEnd + '",';
                
                // building address
                String addressJson = updateShippingForSKU(item, order);
                requestBody += '"buildingAddress":' + addressJson + ',';

                
                // Floor numbers
                requestBody += '"floorNumbers":' + floorNumbersJson + ',';
                
                // BOM Order Lines
                requestBody += '"bomOrderLines":[';
                for (Integer j = 0; j < bomItems.size(); j++) {
                    OrderItem bomItem = bomItems[j];
                    requestBody += '{';
                    requestBody += '"nseModel":"' + bomItem.Product2.ProductCode + '",';
                    requestBody += '"quantity":' + bomItem.Quantity;
                    requestBody += '}';
                    if (j < bomItems.size() - 1) requestBody += ',';
                }
                requestBody += ']';
                
                requestBody += '}';
                if (i < subscriptionItems.size() - 1) requestBody += ',';
            }
            
            requestBody += ']'; // close subscriptionItems
            requestBody += '}'; // close main JSON
            
            return requestBody;
        }catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in CMP JSON creation: ' + e.getMessage());
            return null;
        }
    }
    
    /**@@
        #Method Name   : updateShippingForSKU
        #DESCRIPTION   : This method is used to map address
        #Paramaters    : item OrderItem, order Order
        #Return Type   : String
    @@**/
    private static String updateShippingForSKU(OrderItem item, Order order) {
        try{
            String street, city, state, country, postalCode;
            
            if (item.Locations__r != null) {
                street = item.Locations__r.Address__Street__s;
                city = item.Locations__r.Address__City__s;
                state = item.Locations__r.Address__StateCode__s;
                country = item.Locations__r.Address__CountryCode__s;
                postalCode = item.Locations__r.Address__PostalCode__s;
            } else {
                street = order.ShippingStreet;
                city = order.ShippingCity;
                state = order.ShippingState;
                country = order.ShippingCountry;
                postalCode = order.ShippingPostalCode;
            }
            Map<String, Object> addressMap = new Map<String, Object>{
                'address1' => street,
                    'address2' => null,
                    'city'     => city,
                    'state'    => state,
                    'country'  => country,
                    'zip'      => postalCode
                    };
                        
                        String addressJson = JSON.serialize(addressMap);
            return addressJson;
        } catch (Exception e) {
            NileException.logException(e);
            return '';
        }
    }
    
    /**@@
        #Method Name   : SendOrdertoCMPInt
        #DESCRIPTION   : This method is used to call SendOrdertoCMP method
        #Paramaters    : orderId String, shippingCountry String
        #Return Type   : null
    @@**/
    @AuraEnabled
    public static void SendOrdertoCMPInt(String orderId, String shippingCountry){
        try{
            request req = new request();
            req.OrderId = orderId;
            req.shippingCountry = shippingCountry;
            
            List<Request> requestList = new List<Request>();
            requestList.add(req);
            SendOrdertoCMP(requestList);
        }catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in CMP creation: ' + e.getMessage());
        }
    }
    
    public class Request
    {
        @InvocableVariable(label = 'Order Id' required = true)
        public String OrderId;
        
        @InvocableVariable(label = 'Shipping Country' required = true)
        public String shippingCountry;
    }
}