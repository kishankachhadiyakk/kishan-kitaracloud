/**@@
#APEX CLASS NAME  : CMPIntegrationResponse
#DESCRIPTION      : This Apex class used to deserialize JSON responsel Body
@@**/
public class CMPIntegrationResponse{
	public String id;	//7cdf952a-e768-49ac-bcbd-21f0b93163f9
	public String crmServiceOrderNo;	//00000433
	public String crmServiceOrderId;	//801WF00000KAIJWYA5
	public String tenantId;	//4944fb55-3cd4-45c4-ab3f-f1e4d6bdcef4
	public String crmAccountId;	//0015f000028qIQMAA2
	public String crmAccountName;	//New England Wire Products
	public String crmSalesContact;	//Puneet Agarwal
	public String orderStartDate;	//2025-04-08T00:00:00Z
	public String orderEndDate;	//2030-04-07T00:00:00Z
	public String billingFrequency;	//Annually
	public String paymentTerms;	//Net 30
	public String ordercurrency;	//USD
	public cls_billToAddress billToAddress;
	public cls_shipToAddress shipToAddress;
	public cls_subscriptionItems[] subscriptionItems;
	public String status;	//received
	class cls_billToAddress {
		public String contactName;	//Bidisha Islam
	}
	class cls_shipToAddress {
		public String address1;	//9 Mohawk Drive
		public String city;	//Leominster
		public String state;	//MA
		public String country;	//US
		public String zip;	//01453
	}
	class cls_subscriptionItems {
		public String crmServiceOrderLineId;	//802WF000009nKZuYAM
		public boolean hasBomItems;
		public Integer quantity;	//1
		public Integer totalContractValue;	//993529
		public Integer contractTerm;	//60
		public String startDate;	//2025-04-08T00:00:00Z
		public String endDate;	//2030-04-07T00:00:00Z
		public cls_buildingAddress buildingAddress;
		//public cls_floorNumbers[] floorNumbers;
		public cls_bomOrderLines[] bomOrderLines;
		public String status;	//new
		public String id;	//ab678606-46dd-405f-a494-fd19faaad6c7
	}
	class cls_buildingAddress {
		public String address1;	//1 Jacob Gates Road
		public String city;	//Harvard
		public String state;	//Massachusetts
		public String country;	//United States
		public String zip;	//01451
	}
	class cls_floorNumbers {
	}
	class cls_bomOrderLines {
		public String nseModel;	//NWA1000
		public Integer quantity;	//108
	}
	public static CMPIntegrationResponse parse(String json){
		return (CMPIntegrationResponse) System.JSON.deserialize(json, CMPIntegrationResponse.class);
	}

	/*static testMethod void testParse() {
		String json=		'{'+
		'    "id": "7cdf952a-e768-49ac-bcbd-21f0b93163f9",'+
		'    "crmServiceOrderNo": "00000433",'+
		'    "crmServiceOrderId": "801WF00000KAIJWYA5",'+
		'    "tenantId": "4944fb55-3cd4-45c4-ab3f-f1e4d6bdcef4",'+
		'    "crmAccountId": "0015f000028qIQMAA2",'+
		'    "crmAccountName": "New England Wire Products",'+
		'    "crmSalesContact": "Puneet Agarwal",'+
		'    "orderStartDate": "2025-04-08T00:00:00Z",'+
		'    "orderEndDate": "2030-04-07T00:00:00Z",'+
		'    "billingFrequency": "Annually",'+
		'    "paymentTerms": "Net 30",'+
		'    "currency": "USD",'+
		'    "billToAddress": {'+
		'        "contactName": "Bidisha Islam"'+
		'    },'+
		'    "shipToAddress": {'+
		'        "address1": "9 Mohawk Drive",'+
		'        "city": "Leominster",'+
		'        "state": "MA",'+
		'        "country": "US",'+
		'        "zip": "01453"'+
		'    },'+
		'    "subscriptionItems": ['+
		'        {'+
		'            "crmServiceOrderLineId": "802WF000009nKZuYAM",'+
		'            "hasBomItems": true,'+
		'            "quantity": 1,'+
		'            "totalContractValue": 993529,'+
		'            "contractTerm": 60,'+
		'            "startDate": "2025-04-08T00:00:00Z",'+
		'            "endDate": "2030-04-07T00:00:00Z",'+
		'            "buildingAddress": {'+
		'                "address1": "1 Jacob Gates Road",'+
		'                "city": "Harvard",'+
		'                "state": "Massachusetts",'+
		'                "country": "United States",'+
		'                "zip": "01451"'+
		'            },'+
		'            "floorNumbers": [],'+
		'            "bomOrderLines": ['+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 108'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 24'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW1500",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 133'+
		'                },'+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 12'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 2'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 14'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                }'+
		'            ],'+
		'            "status": "new",'+
		'            "id": "ab678606-46dd-405f-a494-fd19faaad6c7"'+
		'        },'+
		'        {'+
		'            "crmServiceOrderLineId": "802WF000009nKZzYAM",'+
		'            "hasBomItems": true,'+
		'            "quantity": 1,'+
		'            "totalContractValue": 92469,'+
		'            "contractTerm": 60,'+
		'            "startDate": "2025-04-08T00:00:00Z",'+
		'            "endDate": "2030-04-07T00:00:00Z",'+
		'            "buildingAddress": {'+
		'                "address1": "49 Depot Street",'+
		'                "city": "Kingfield",'+
		'                "state": "Maine",'+
		'                "country": "United States",'+
		'                "zip": "04947"'+
		'            },'+
		'            "floorNumbers": [],'+
		'            "bomOrderLines": ['+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 108'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 24'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW1500",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 133'+
		'                },'+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 12'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 2'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 14'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                }'+
		'            ],'+
		'            "status": "new",'+
		'            "id": "acb52a90-b613-4488-a848-6e749b2eae02"'+
		'        }'+
		'    ],'+
		'    "status": "received"'+
		'}';
		CMPIntegrationResponse obj = parse(json);
		System.assert(obj != null);
	}*/
}