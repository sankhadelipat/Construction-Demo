import { LightningElement, wire, track } from 'lwc';
import getQuoteMetrics from '@salesforce/apex/QuoteDashboardController.getQuoteMetrics';

export default class QuoteDashboard extends LightningElement {
    @track metrics = {};

    @wire(getQuoteMetrics)
    wiredMetrics({ error, data }) {
        if (data) {
            this.metrics = data;
        } else if (error) {
            console.error('Error fetching metrics', error);
        }
    }

    get totalPipelineValue() {
        return this.formatCurrency(this.metrics.totalPipelineValue);
    }

    get totalPipelineCount() {
        return this.metrics.totalPipelineCount || 0;
    }

    get highlyLikelyValue() {
        return this.formatCurrency(this.metrics.highlyLikelyValue);
    }

    get securedValue() {
        return this.formatCurrency(this.metrics.securedValue);
    }

    formatCurrency(value) {
        return value ? `$${Number(value).toLocaleString()}` : '$0';
    }
}