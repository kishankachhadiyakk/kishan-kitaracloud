/**@@
#APEX CLASS NAME       :    DataFactory
#DESCRIPTION           :    This is Utility class used for test data creation
@@**/
@isTest
public class DataFactory{
        /**@@
    #DESCRIPTION     : Creating test Account records 
    #Paramaters      : None
    #Return Type     : Account
    @@**/
    Public static Account createAccount(){
        Account ac = new Account();
        ac.Name = 'Test Account';
        ac.BillingPostalCode = '87687';
        ac.Description = 'description';
        ac.Industry = 'Aerospace';
		ac.Merged__c = FALSE;
        ac.Type = 'Analyst';
        ac.Tenant_Id__c = 'TEST-TENANT-123';
        ac.NumberOfEmployees = 55;
        ac.CustomerSegment__c = 'SMB';
        ac.Industry = 'Government';
         
        insert ac; 
        return ac; 
     }//END OF Account INSERT
    
        /**@@
    #DESCRIPTION     : Creating test Account records 
    #Paramaters      : None
    #Return Type     : Account
    @@**/
    Public static Account createAccountUS(){
    // Create test Accounts
        Account acc1 = new Account(
            Name = 'Test Account 1',
            BillingCountry = 'United States',
            BillingState = 'DC',
            Type = '',
            OwnerId = UserInfo.getUserId(),
            BillingPostalCode = '12345'
        );
        insert acc1;
         return acc1; 
     }//END OF Account INSERT
    
    /**@@
    #DESCRIPTION     : Creating test Account records 
    #Paramaters      : None
    #Return Type     : Account
    @@**/
    Public static Account createAccountUSNonPartner(){
    // Create test Accounts
        Account acc1 = new Account(
            Name = 'Test Account US',
                BillingCountry = 'United States',
                BillingState = 'NJ',
                BillingPostalCode = '07001',
                Type = 'Standard Account'
        );
        insert acc1;
         return acc1; 
     }//END OF Account INSERT
    
       /**@@
    #DESCRIPTION     : Creating test Account records 
    #Paramaters      : None
    #Return Type     : Account
    @@**/
    Public static Account createAccountJapan(){
    // Create test Accounts
        Account acc2 = new Account(
            Name = 'Test Account Kishan',
            BillingCountry = 'Japan',
            Type = 'Other',
            OwnerId = UserInfo.getUserId(),
            SA__c = UserInfo.getUserId(),
            BillingPostalCode = '89890'
        );
        insert acc2;
        return acc2; 
     }//END OF Account INSERT
    
       /**@@
    #DESCRIPTION     : Creating test Account records 
    #Paramaters      : None
    #Return Type     : Account
    @@**/
    Public static Account createAccountSA(){
    // Create test Accounts
        Account acc3 = new Account(
            Name = 'Test Account Saudi Arabia',
            BillingCountry = 'Saudi Arabia',
            Type = 'MSP Account',
            OwnerId = UserInfo.getUserId(),
            BillingPostalCode = '43432'
        );
        insert acc3;
        return acc3; 
     }//END OF Account INSERT
    
        /**@@
    #DESCRIPTION     : Creating test Contact records 
    #Paramaters      : None
    #Return Type     : Contact
    @@**/
    Public static Contact createContact(Account ac){
        Contact con = new Contact();
        con.FirstName = 'Test';
        con.LastName = 'test Contact';
        con.Email = 'test@test.com';
        con.AccountId = ac.Id;
       
        insert con; 
        return con; 
     }//END OF Contact INSERT
	
 	/**@@
    #DESCRIPTION     : Creating test Opportunity records 
    #Paramaters      : Account
    #Return Type     : Opportunity
    @@**/    
    Public static Opportunity createOpportunity(Account ac){
        Opportunity opp = new Opportunity();
        opp.Name = 'Test Opportunity';
        opp.AccountId = ac.Id;
        opp.StageName = 'Qualifying';
        opp.CloseDate = Date.today().addDays(30);
        opp.Billing_Address__CountryCode__s = 'US';
        opp.Initiated_By__c = 'Nile Initiated';
        opp.X3rd_Party_Details__c = 'test Details';
        opp.Pricebook2Id = Test.getStandardPricebookId();

        insert opp; 
        return opp; 
    }//END OF Opportunity INSERT
    
    /**@@
    #DESCRIPTION     : Creating test SBQQ__Quote__c records 
    #Paramaters      : Account, Opportunity
    #Return Type     : SBQQ__Quote__c 
    @@**/
    Public static SBQQ__Quote__c createQuote(Account ac, Opportunity opp){
        SBQQ__Quote__c quote = new SBQQ__Quote__c();
        quote.SBQQ__Account__c = ac.Id;
        quote.SBQQ__Opportunity2__c = opp.Id;
        quote.SBQQ__Status__c = 'Draft';
        quote.SBQQ__StartDate__c = System.today();
        quote.SBQQ__SubscriptionTerm__c = 12;
        quote.SBQQ__Primary__c = TRUE;
        quote.Generate_Services_Summary__c = true;
        quote.SBQQ__PricebookId__c = Test.getStandardPricebookId();

        insert quote; 
        return quote; 
     }//END OF SBQQ__Quote__c INSERT
    
    /**@@
    #DESCRIPTION     : updating test Pricebook2 records 
    #Paramaters      : None
    #Return Type     : Pricebook2
    @@**/
    Public static Pricebook2 updatePricebook(){
    Pricebook2 standardPricebook = new Pricebook2();
        standardPricebook.Id = Test.getStandardPricebookId();
        standardPricebook.IsActive = true;
        update standardPricebook;
        return standardPricebook;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Product2 records 
    #Paramaters      : None
    #Return Type     : Product2
    @@**/
    Public static Product2 createProduct(){
        Product2 testProduct = new Product2();
        testProduct.Name = 'Nile Access Service, Test Product';
        testProduct.ProductCode = 'TEST-PROD-001';
        testProduct.IsActive = true;
        testProduct.SBQQ__SubscriptionTerm__c = 12;
        testProduct.Family = 'Nile Access Service';
        testProduct.Sellable__c = true;
        testProduct.NetSuite_Id__c = 'NS_PROD_001';
        insert testProduct;
        return testProduct;
    }
    
    /**@@
    #DESCRIPTION     : Creating test PricebookEntry records 
    #Paramaters      : None
    #Return Type     : PricebookEntry
    @@**/
    Public static PricebookEntry createPricebookEntry(Pricebook2 standardPricebook, Product2 testProduct){
        PricebookEntry standardPricebookEntry = new PricebookEntry();
        standardPricebookEntry.Pricebook2Id = standardPricebook.Id;
        standardPricebookEntry.Product2Id = testProduct.Id;
        standardPricebookEntry.UnitPrice = 100.00;
        standardPricebookEntry.IsActive = true;
        insert standardPricebookEntry;
        return standardPricebookEntry;
    }
    
	/**@@
    #DESCRIPTION     : Creating test OpportunityLineItem records 
    #Paramaters      : None
    #Return Type     : OpportunityLineItem
    @@**/
    Public static OpportunityLineItem createOpportunityLineItem(Opportunity opp, PricebookEntry standardPricebookEntry, Product2 testProduct){        
        OpportunityLineItem oppLineItem = new OpportunityLineItem();
        oppLineItem.OpportunityId = opp.Id;
        oppLineItem.PricebookEntryId = standardPricebookEntry.Id;
        oppLineItem.Product2Id = testProduct.Id;
        oppLineItem.Quantity = 1;
        oppLineItem.UnitPrice = 100.00;
        insert oppLineItem;
        return oppLineItem;
    }
    
    /**@@
    #DESCRIPTION     : Creating test SBQQ__QuoteLine__c records 
    #Paramaters      : None
    #Return Type     : SBQQ__QuoteLine__c
    @@**/
    Public static SBQQ__QuoteLine__c createQuoteLine(SBQQ__Quote__c quote, Account testAccount, Locations__c testLocation, Product2 testProduct, PricebookEntry standardPricebookEntry){
        SBQQ__QuoteLine__c testQuoteLine = new SBQQ__QuoteLine__c();
        testQuoteLine.SBQQ__Quote__c = quote.Id;
        testQuoteLine.Account__c = testAccount.Id;
        testQuoteLine.Locations__c = testLocation.Id;
        testQuoteLine.SBQQ__Product__c = testProduct.Id;
        testQuoteLine.SBQQ__PricebookEntryId__c = standardPricebookEntry.Id;
        testQuoteLine.SBQQ__Quantity__c = 1;
        testQuoteLine.SBQQ__ListPrice__c = 100.00;
        testQuoteLine.SBQQ__NetPrice__c = 100.00;
        testQuoteLine.SBQQ__StartDate__c = Date.today();
        testQuoteLine.SBQQ__EndDate__c = Date.today().addMonths(12);
        testQuoteLine.SBQQ__SubscriptionTerm__c = 12;
        testQuoteLine.TCV_Price__c = 1000;
        insert testQuoteLine;
        return testQuoteLine;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Locations__c records 
    #Paramaters      : None
    #Return Type     : Locations__c 
    @@**/
    Public static Locations__c createLocation(Account testAccount){
        Locations__c loc = new Locations__c();
        loc.Name = 'Test Location';
        loc.Account__c = testAccount.Id;
        loc.Sq_ft_per_Floor__c = 50;
        loc.Address__Street__s = '123 Test St';
        loc.Address__City__s = 'Test City';
        loc.Address__StateCode__s = 'IN';
        loc.Address__CountryCode__s = 'US';
        loc.Address__PostalCode__s = '12345';
        loc.Floor__c = '8';
        insert loc;
        return loc;
    }
    

    /**@@
    #DESCRIPTION     : Creating test Partner__c records 
    #Paramaters      : None
    #Return Type     : Partner__c
    @@**/
    Public static Partner__c createPartner(){
        Partner__c p = new Partner__c();
        p.First_Name__c = 'Test ';
        p.Last_Name__c = 'test v2';
        p.Name = 'Test St';
        insert p;
        return p;
    }
    
        /**@@
    #DESCRIPTION     : Creating test Contact records 
    #Paramaters      : None
    #Return Type     : Contact
    @@**/
    Public static Contact createPartnerContact(Partner__c part){
        Contact con = new Contact();
        con.FirstName = 'Test';
        con.LastName = 'test Contact';
        con.Email = 'test123@test.com';
        con.Partner_Account_ID__c = part.Id;
       
        insert con; 
        return con; 
     }//END OF Contact INSERT
	
    /**@@
    #DESCRIPTION     : Creating test sbaa__Approval__c records 
    #Paramaters      : sbaa__Status__c,sbaa__ApprovalStep__c, sbaa__RecordField__c, SBQQ__Quote__c
    #Return Type     : sbaa__Approval__c
    @@**/
    public static sbaa__Approval__c createApprovalRecord(String status, Integer step, String recordField, SBQQ__Quote__c quote) {
        sbaa__Approval__c approval = new sbaa__Approval__c(
            sbaa__Status__c = status,
            sbaa__ApprovalStep__c = step,
            sbaa__RecordField__c = recordField
        );
        insert approval;
        return approval;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Territory Assignment records 
    #Paramaters      : None
    #Return Type     : Territory_Assignment__c
    @@**/
    Public static Territory_Assignment__c createTerritoryAssignmentJapan(User u){
    // Create Territory Assignment for US
        Territory_Assignment__c taUS = new Territory_Assignment__c(
            State_Province__c = 'DC',
            AE__c = u.Id,
            //ADR__c = u.Id,
            SA__c = u.Id,
            Country__c = 'Japan'
        );
        insert taUS;
        return  taUS;
    }
    /**@@
    #DESCRIPTION     : Creating test Territory Assignment records 
    #Paramaters      : None
    #Return Type     : Territory_Assignment__c
    @@**/
    Public static Territory_Assignment__c createTerritoryAssignmentSA(User u){
    // Create Territory Assignment for Saudi Arabia
        Territory_Assignment__c taSA = new Territory_Assignment__c(
            AE__c = u.Id,
            //ADR__c = u.Id,
            SA__c = u.Id,
            Country__c = 'Saudi Arabia'
        );
        insert taSA;
        return  taSA;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Territory Assignment records 
    #Paramaters      : None
    #Return Type     : Territory_Assignment__c
    @@**/
    Public static Territory_Assignment__c createTerritoryAssignmentUS(User u){
    // Create Territory Assignment for US
        Territory_Assignment__c taUS = new Territory_Assignment__c(
            State_Province__c = 'DC;MI',
            AE__c = u.Id,
            ADR__c = u.Id,
            SA__c = u.Id,
            Country__c = 'United States'
        );
        insert taUS;
        return taUS;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Territory Assignment records 
    #Paramaters      : None
    #Return Type     : Territory_Assignment__c
    @@**/
    Public static User createAeUser(){
    // Create test Users
        User aeUser = new User( 
            FirstName = 'Zoe',
            LastName = 'Gum',
            Email = 'zoe.gum@test.com',
            Username = 'zoe.gum@test.com' + System.currentTimeMillis(),
            Alias = 'zoeg',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            LanguageLocaleKey = 'en_US',
            IsActive = true
        );
        insert aeUser;
        return aeUser;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Territory Assignment records 
    #Paramaters      : None
    #Return Type     : Territory_Assignment__c
    @@**/
    Public static User createSaUser(){
    // Create test Users
        UserRole ur = [SELECT Id FROM UserRole Where name = 'SA'];
            User saUser = new User( 
                FirstName = 'Zoe',
                LastName = 'Gum SA',
                Email = 'zoe.gumSA@test.com',
                Username = 'zoe.gumSA@test.com' + System.currentTimeMillis(),
                Alias = 'zoegsa',
                TimeZoneSidKey = 'America/Los_Angeles',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                UserRoleId  = ur.Id,
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'Outside Sales' LIMIT 1].Id,
                LanguageLocaleKey = 'en_US'
            );
        insert saUser;
        return saUser;
    }
    
        /**@@
    #DESCRIPTION     : Creating test ADR user records 
    #Paramaters      : None
    #Return Type     : user
    @@**/
    Public static User createADRUser(){
    // Create test Users
        UserRole ur = [SELECT Id FROM UserRole Where name = 'SA'];
            User adrUser = new User( 
                FirstName = 'rahul',
                LastName = 'p ADR',
                Email = 'rahul-ext@nilesecure.com',
                Username = 'rahul.padr@test.com' + System.currentTimeMillis(),
                Alias = 'rahulp',
                TimeZoneSidKey = 'America/Los_Angeles',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                UserRoleId  = ur.Id,
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'ADR' LIMIT 1].Id,
                LanguageLocaleKey = 'en_US',
                IsActive = true
            );
        insert adrUser;
        return adrUser;
    }
    
    /**@@
    #DESCRIPTION     : Creating test Opportunity records 
    #Paramaters      : Account
    #Return Type     : Opportunity
    @@**/    
    Public static Opportunity createOpportunityForNj(Account ac){
        Opportunity opp = new Opportunity(Name = 'Test Opportunity',
                AccountId = ac.Id,
                StageName = 'Qualifying',
                CloseDate = Date.today().addDays(30),
                Type = 'New Business', // Not 'Renewal' to match the query criteria
                Billing_Address__StateCode__s = 'NJ',
                Billing_Address__PostalCode__s = '07001',
                Billing_Address__CountryCode__s = 'US',
                Initiated_By__c = 'Nile Initiated',
                X3rd_Party_Details__c = 'test Details');

        insert opp; 
        return opp; 
    }//END OF Opportunity INSERT
    
    /**@@
    #DESCRIPTION     : Creating test Order records 
    #Paramaters      : Account
    #Return Type     : Order
    @@**/    
    Public static Order createOrder(Account acc, Opportunity opp, Pricebook2 pb){
        Order ord = new Order(Name = 'Test Order',
            AccountId = acc.Id,
            EffectiveDate = Date.today(),
            EndDate = Date.today().addMonths(1),
            Status = 'Draft',
            OpportunityId = opp.Id,
            PoNumber = 'PO-456',
            Pricebook2Id = pb.Id,
            BillingStreet = '123 Billing St',
            BillingCity = 'Billing City',
            BillingState = 'CA',
            BillingPostalCode = '90001',
            BillingCountry = 'USA',
            ShippingStreet = '123 Shipping St',
            ShippingCity = 'Shipping City',
            ShippingState = 'CA',
            ShippingPostalCode = '90002',
            ShippingCountry = 'USA'
                );

        insert ord; 
        return ord; 
    }//END OF Order INSERT
    
    /**@@
    #DESCRIPTION     : Creating test Order records 
    #Paramaters      : Order, Product2, PricebookEntry, Locations__c
    #Return Type     : OrderItem
    @@**/    
    Public static OrderItem createOrderItem(Order ord, Product2 prod, PricebookEntry pbe, Locations__c location){
        OrderItem ordItem = new OrderItem(OrderId = ord.Id,
            Quantity = 1,
            UnitPrice = 100,
            Product2Id = prod.Id,
            PricebookEntryId = pbe.Id,
            ServiceDate = Date.today(),
            EndDate = Date.today().addMonths(1),
            TCV_Price__c = 100,
            Locations__c = location.Id
                );

        insert ordItem; 
        return ordItem; 
    }//END OF OrderItem INSERT
   
}