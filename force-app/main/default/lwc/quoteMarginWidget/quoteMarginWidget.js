import { LightningElement, api, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';

import QUOTED_REVENUE from '@salesforce/schema/Quote.Quoted_Revenue__c';
import ACTUAL_COST from '@salesforce/schema/Quote.Actual_Cost__c';
import QUOTED_MARGIN from '@salesforce/schema/Quote.Quoted_Margin__c';
import MARGIN_VARIANCE from '@salesforce/schema/Quote.Margin_Variance__c';
import MARGIN_VARIANCE_PERCENT from '@salesforce/schema/Quote.Margin_Variance1__c';

export default class QuoteMarginWidget extends LightningElement {
    @api recordId;
    quote;
    showDetails = false;

    connectedCallback() {
    console.log('RecordId received:', this.recordId); // Should not be undefined
}


   @wire(getRecord, {
    recordId: '$recordId',
    fields: [
        QUOTED_REVENUE,
        ACTUAL_COST,
        QUOTED_MARGIN,
        MARGIN_VARIANCE,
        MARGIN_VARIANCE_PERCENT
    ]
})
wiredQuote({ data, error }) {
    if (data) {
        console.log('Quote record loaded:', data);
        this.quote = data.fields;
    } else if (error) {
        console.error('Error loading quote record:', JSON.stringify(error, null, 2));
    }
}


    get marginPercent() {
        if (!this.quote) return 0;
        const rawValue = this.quote.Margin_Variance1__c?.value || 0;
        return rawValue / 100; // Convert 12.21 → 0.1221
    }

    get marginClass() {
        return this.marginPercent >= 0 ? 'green-text' : 'red-text';
    }

    get viewLabel() {
        return this.showDetails ? 'Show Summary' : 'Show Details';
    }

    toggleView() {
        this.showDetails = !this.showDetails;
    }
}