@isTest
public class AccountAsyncUpdaterTest {

    @isTest
    static void testAccountAsyncUpdater() {
        // Step 1: Create Test Accounts
        List<Account> accList = new List<Account>();
        for(Integer i = 0; i < 5; i++) {
            accList.add(new Account(Name = 'Test Account ', BillingPostalCode = '94102' + i));
        }
        insert accList;

        // Step 2: Prepare UpdateDataWrapper list
        List<AccountStateCompareController.UpdateDataWrapper> updateWrapperList = 
            new List<AccountStateCompareController.UpdateDataWrapper>();

        for (Account acc : accList) {
            AccountStateCompareController.UpdateDataWrapper wrapObj = 
                new AccountStateCompareController.UpdateDataWrapper();
            wrapObj.Id = acc.Id;
            wrapObj.newId = 'Updated Name'; // assign value for test
            updateWrapperList.add(wrapObj);
        }

        // Step 3: Enqueue Queueable Class
        Test.startTest();
        System.enqueueJob(new AccountAsyncUpdater(updateWrapperList, 'Name'));
        Test.stopTest();

        // Step 4: Validate Results
        List<Account> updatedAccs = [
            SELECT Id, Name FROM Account WHERE Id IN :accList
        ];

        for(Account acc : updatedAccs){
            System.assertEquals('Updated Name', acc.Name, 'Name should be updated');
        }
    }
}