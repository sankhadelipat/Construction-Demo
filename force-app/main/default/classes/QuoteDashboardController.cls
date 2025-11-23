public with sharing class QuoteDashboardController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Decimal> getQuoteMetrics() {
        Map<String, Decimal> metrics = new Map<String, Decimal>{
            'totalPipelineValue' => 0,
            'totalPipelineCount' => 0,
            'highlyLikelyValue' => 0,
            'securedValue' => 0
        };

        // Query all quotes we need
        for (AggregateResult ar : [
            SELECT Quote_Status__c status,
                   SUM(Final_Quoted_Price__c) totalPrice,
                   COUNT(Id) totalCount
            FROM Quote
            GROUP BY ROLLUP(Quote_Status__c)
        ]) {
            String status = (String) ar.get('status');
            Decimal totalPrice = (Decimal) ar.get('totalPrice');
            Decimal totalCount = (Decimal) ar.get('totalCount');

            if (status != null) {
				Decimal currentTotalValue = metrics.containsKey('totalPipelineValue') 
					? (Decimal) metrics.get('totalPipelineValue') 
					: 0;
				Decimal currentTotalCount = metrics.containsKey('totalPipelineCount') 
					? (Decimal) metrics.get('totalPipelineCount') 
					: 0;

				metrics.put('totalPipelineValue', currentTotalValue + totalPrice);
				metrics.put('totalPipelineCount', currentTotalCount + totalCount);
			}

			// Now check for specific status values
			if (status == 'Highly Probable') {
				metrics.put('highlyLikelyValue', totalPrice);
			} else if (status == 'Secured') {
				metrics.put('securedValue', totalPrice);
			}
        }
        return metrics;
    }
}