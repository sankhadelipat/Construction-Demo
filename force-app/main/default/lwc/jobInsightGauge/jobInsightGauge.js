import { LightningElement, api, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';
import { loadScript } from 'lightning/platformResourceLoader';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import PROFIT_FLAG from '@salesforce/schema/Job__c.Profit_Risk_Flag__c';
import PRIORITY_SCORE from '@salesforce/schema/Job__c.Priority_Score__c';
import REASON from '@salesforce/schema/Job__c.Profit_Risk_Reason__c';

const FIELDS = [PROFIT_FLAG, PRIORITY_SCORE, REASON];

export default class JobInsightGauge extends LightningElement {
    @api recordId;

    priorityScore = 0;
    isProfitAtRisk = false;
    reason = '';
    chart;
    chartJsLoaded = false;
    jobDataLoaded = false;
    nothingToPredict = false;
    _wiredRecord;

    renderedCallback() {
        if (this.chartJsLoaded) return;

        loadScript(this, ChartJS)
            .then(() => {
                this.chartJsLoaded = true;
                this.tryRenderChart();
            })
            .catch((error) => {
                console.error('Error loading Chart.js', error);
            });
    }

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredJob(value) {
        this._wiredRecord = value;
        const { data, error } = value;

        if (data) {
            const scoreField = data.fields.Priority_Score__c?.value;
            const riskFlag = data.fields.Profit_Risk_Flag__c?.value;
            const reasonField = data.fields.Profit_Risk_Reason__c?.value;

            const isEmpty =
                (scoreField === null || scoreField === undefined) &&
                (riskFlag === null || riskFlag === undefined) &&
                (reasonField === null || reasonField === undefined || reasonField.trim() === '');

            if (isEmpty) {
                this.nothingToPredict = false;
                this.priorityLevel = 'Data Missing';
                this.isProfitAtRisk = 'Data Missing';
                this.reason = 'Missing Data';
                this.jobDataLoaded = true;
                setTimeout(() => this.tryRenderChart(), 50);
                return;
            }

            // Normal logic
            this.nothingToPredict = false;
            this.priorityLevel = scoreField || 'Not Quoted';
            this.isProfitAtRisk = String(riskFlag);
            this.reason = reasonField || 'N/A';
            this.jobDataLoaded = true;

            setTimeout(() => this.tryRenderChart(), 50);
        } else if (error) {
            console.error('Error loading Job__c:', error);
            this.showNothingToPredict();
        }
    }

    showNothingToPredict() {
        this.nothingToPredict = true;
        const canvas = this.template.querySelector('.gaugeCanvas');
        if (canvas) {
            canvas.style.display = 'none';
        }
        const container = canvas?.parentElement;
        if (this.chart) {
            this.chart.destroy();
            this.chart = null;
        }

        container?.querySelectorAll('div')?.forEach(div => div.remove());
        const label = document.createElement('div');
        label.innerHTML = `
           <div style="
            text-align:center;
            font-size:1.2rem;
            font-weight:bold;
            color:#888;
            background: #f9f9f9;
            padding: 12px 16px;
            border-radius: 8px;
            box-shadow: 0 2px 6px rgba(0,0,0,0.1);
            animation: fadeIn 0.5s ease-in-out;
        ">
            Nothing to Predict
        </div>`;
        label.style.position = 'absolute';
        label.style.top = '50%';
        label.style.left = '50%';
        label.style.transform = 'translate(-50%, -50%)';
        label.style.pointerEvents = 'none';

        container?.appendChild(label);
    }

    tryRenderChart() {
        if (this.nothingToPredict) {
            return;
        }

        if (this.chartJsLoaded && this.jobDataLoaded) {
            if (this.chart) {
                this.chart.destroy();
            }
            this.initChart();
        }
    }

    initChart() {
        const canvas = this.template.querySelector('canvas');
        const ctx = canvas.getContext('2d');

        // Profit status
        let profitLabel = '';
        const profitFlag = String(this.isProfitAtRisk).trim();

        if (profitFlag === 'true') {
            profitLabel = '<span style="color:red;">At Risk</span>';
        } else if (profitFlag === 'false') {
            profitLabel = '<span style="color:green;">Healthy</span>';
        } else if (profitFlag === 'Data Missing') {
            profitLabel = '<span style="color:gray;">Data Missing</span>';
        }

        // Reason logic
        let storeReasonLabel = '';
        if (profitFlag === 'true') {
            storeReasonLabel = (this.reason && this.reason !== 'Missing Data')
                ? `<strong><br>Reason:</strong> <span style="color:blue;">${this.reason}</span><br/>`
                : `<strong><br>Reason:</strong> <span style="color:gray;">Missing Data</span><br/>`;
        } else if (profitFlag === 'false') {
            storeReasonLabel = `<strong><br>Reason:</strong> <span style="color:green;">No Risk</span><br/>`;
        } else {
            storeReasonLabel = `<strong><br>Reason:</strong> <span style="color:gray;">Missing Data</span><br/>`;
        }

        // Gauge score and color
        let score = 0;
        let riskColor = '#eeeeee';

        if (this.priorityLevel === 'Data Missing' || this.reason === 'Missing Data') {
            score = 1;
            riskColor = '#999999';
        } else if (this.priorityLevel === 'High') {
            score = 100;
            riskColor = '#FF0000';
        } else if (this.priorityLevel === 'Medium') {
            score = 50;
            riskColor = '#FFA500';
        } else if (this.priorityLevel === 'Low') {
            score = 40;
            riskColor = '#00B400';
        } else {
            score = 1;
            riskColor = '#00B400';
        }

        // Draw Chart.js gauge
        this.chart = new window.Chart(ctx, {
            type: 'doughnut',
            data: {
                datasets: [{
                    data: [score, 100 - score],
                    backgroundColor: [riskColor, '#eeeeee'],
                    cutout: '75%',
                    borderWidth: 0
                }]
            },
            options: {
                rotation: -90,
                circumference: 180,
                plugins: {
                    tooltip: { enabled: false },
                    legend: { display: false }
                }
            }
        });

        // Add center label
        const parent = this.template.querySelector('.gaugeCanvas').parentElement;
        const centerLabel = document.createElement('div');
        centerLabel.innerHTML = `
            <div style="font-size:1.2rem; font-weight: bold;">
                ${this.priorityLevel === 'Data Missing' ? 'Data Missing' : this.priorityLevel}
            </div>`;
        centerLabel.style.position = 'absolute';
        centerLabel.style.top = '90%';
        centerLabel.style.left = '50%';
        centerLabel.style.transform = 'translate(-50%, -50%)';
        centerLabel.style.pointerEvents = 'none';
        centerLabel.style.textAlign = 'center';
        parent.appendChild(centerLabel);

        // Add right-side labels
        const rightLabel = document.createElement('div');
        rightLabel.innerHTML = `
            <div style="font-size:0.9rem;margin-left:-120px;margin-top:-130px;">
                <strong>Profit:</strong> ${profitLabel}
                ${storeReasonLabel}
            </div>`;
        rightLabel.style.position = 'absolute';
        rightLabel.style.top = '50%';
        rightLabel.style.left = '100%';
        rightLabel.style.transform = 'translateY(-50%)';
        rightLabel.style.pointerEvents = 'none';
        rightLabel.style.textAlign = 'left';
        parent.appendChild(rightLabel);
    }
}