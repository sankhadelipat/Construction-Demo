import { LightningElement, api } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class JobProgressCard extends LightningElement {
    _jobRecord; // Internal variable to hold the jobRecord data
    chart;
    chartjsInitialized = false;

    @api
    set jobRecord(value) {
        this._jobRecord = value;
        this.updateChart(); // Call updateChart when jobRecord changes
    }

    get jobRecord() {
        return this._jobRecord;
    }

    renderedCallback() {
        if (this.chartjsInitialized) {
            return;
        }
        this.chartjsInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                // Ensure the canvas is available before initializing the chart
                const canvas = this.template.querySelector('canvas.gauge-chart');
                if (canvas) {
                    this.initializeChart(canvas); // Pass the canvas element to the initialization function
                } else {
                    console.error('Canvas element not found');
                }
            })
            .catch(error => {
                console.error('Error loading ChartJS', error);
            });
    }

    // Initialize the chart with the data from jobRecord
    initializeChart(canvas) {
        const ctx = canvas.getContext('2d');

        let chartColor = '#2ECC71'; // Default: green

        const totalBudgetUsed = this.totalBudgetUsedPercent;
        const laborUsed = this.labourUsedPercent;

        if (totalBudgetUsed > 100) {
            chartColor = '#E74C3C'; // Red
        } else if (totalBudgetUsed >= 75 && laborUsed <= 50) {
            chartColor = '#F39C12'; // Orange
        }

        // Custom plugin to draw text in the center
        const centerTextPlugin = {
            id: 'centerText',
            afterDraw(chart) {
                const { width, height } = chart;
                const ctx = chart.ctx;
                ctx.restore();
                const fontSize = (height / 5).toFixed(2);
                ctx.font = `${fontSize}px Arial`;
                ctx.textBaseline = 'middle';
                ctx.fillStyle = '#000'; // Text color

                let value = chart.config.data.datasets[0].data[0];
                if (value === undefined || value === null || isNaN(value)) {
                    value = 0; // Default to 0 if no valid data is available
                }

                const formattedValue = `${parseFloat(value).toFixed(2)}%`;

                const textX = Math.round((width - ctx.measureText(formattedValue).width) / 2);
                const textY = height / 1.5;
                ctx.fillText(formattedValue, textX, textY);
                ctx.save();
            }
        };

        this.chart = new window.Chart(ctx, {
            type: 'doughnut',
            data: {
                datasets: [{
                    data: [this.totalBudgetUsedPercent, 100 - this.totalBudgetUsedPercent],
                    backgroundColor: [chartColor, '#D5D8DC'], // Green and light gray
                    borderWidth: 0
                }]
            },
            options: {
                rotation: -90,
                circumference: 180,
                cutout: '70%',
                plugins: {
                    legend: { display: false },
                    tooltip: { enabled: false },
                }
            },
            plugins: [centerTextPlugin]
        });
    }

    // Automatically update the chart if jobRecord changes
    updateChart() {
        if (this.chart) {
            this.chart.destroy(); // Destroy the existing chart
        }

        // Reinitialize the chart with new data
        const canvas = this.template.querySelector('canvas.gauge-chart');
        if (canvas) {
            this.initializeChart(canvas);
        }
    }

    get quotedCOGS(){
        if (!this.jobRecord) return 0;
        const margin = (this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c);
        return parseFloat(margin.toFixed(2));
    }
    get actualCOGS(){
        if (!this.jobRecord) return 0;
        const margin = (this.jobRecord.Actual_Labor_Cost__c + this.jobRecord.Cost_of_Total_Material_Used__c);
        return parseFloat(margin.toFixed(2));
    }
    get remainingCOGS(){
        if (!this.jobRecord) return 0;
        const margin = ((this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c)-(this.jobRecord.Actual_Labor_Cost__c + this.jobRecord.Cost_of_Total_Material_Used__c));
        return parseFloat(margin.toFixed(2));
    }
    get quotedProfit(){
        if (!this.jobRecord) return 0;
        const margin = (this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c));
        return parseFloat(margin.toFixed(2));
    }
    get actualProfit(){
        if (!this.jobRecord) return 0;
        const margin = (this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Actual_Labor_Cost__c - this.jobRecord.Cost_of_Total_Material_Used__c));
        return parseFloat(margin.toFixed(2));
    }
    get remainingProfit(){
        if (!this.jobRecord) return 0;
        const margin = ((this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c))-(this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Actual_Labor_Cost__c + this.jobRecord.Cost_of_Total_Material_Used__c)));
        return parseFloat(margin.toFixed(2));
    }
    get labourUsedPercent() {
        if (!this.jobRecord) return 0;
        return (this.jobRecord.Actual_Hours__c / this.jobRecord.Quoted_Hours__c) * 100;
    }

    get materialUsedPercent() {
        if (!this.jobRecord) return 0;
        return this.jobRecord.Total_Materials_Used__c ? (this.jobRecord.Total_Materials_Used__c / this.jobRecord.Total_Material_Used__c) * 100 : 0;
    }

    get totalBudgetUsedPercent() {
        if (!this.jobRecord) return 0;
        return this.jobRecord.Total_Actual_Cost__c ? (this.jobRecord.Total_Actual_Cost__c / this.jobRecord.Final_Quoted_Price__c) * 100 : 0;
    }

    get grossProfit() {
        if (!this.jobRecord) return 0;
        return (this.jobRecord.Final_Quoted_Price__c - this.jobRecord.Total_Actual_Cost__c);
    }

    get grossMargin() {
        if (!this.jobRecord) return 0;
        const margin = ((this.jobRecord.Final_Quoted_Price__c - this.jobRecord.Total_Actual_Cost__c) / this.jobRecord.Final_Quoted_Price__c) * 100;
        return parseFloat(margin.toFixed(2));
    }

    get quotedStyle() {
        if (!this.jobRecord) return '';
        const quoted = this.jobRecord.Final_Quoted_Price__c || 0;
        const width = (quoted / this.totalCost) * 100;
        return `width: ${width}%;`;
    }

    get actualUsedStyle() {
        if (!this.jobRecord) return '';
        const actual = this.jobRecord.Total_Actual_Cost__c || 0;
        const width = (actual / this.totalCost) * 100;
        return `width: ${width}%;`;
    }

    get remainingStyle() {
        if (!this.jobRecord) return '';
        const quoted = this.jobRecord.Final_Quoted_Price__c || 0;
        const actual = this.jobRecord.Total_Actual_Cost__c || 0;
        const remaining = quoted - actual;
        const width = (remaining / this.totalCost) * 100;
        return `width: ${width}%;`;
    }

    get totalCost() {
        const quoted = this.jobRecord?.Final_Quoted_Price__c || 0;
        return quoted > 0 ? quoted : 1;
    }

    get laborRemaining() {
        if(this.jobRecord?.Quoted_Hours__c && this.jobRecord?.Actual_Hours__c){
            return (this.jobRecord.Quoted_Hours__c - this.jobRecord.Actual_Hours__c).toFixed(2);
        }
        return '0.00';
    }

    get materialRemaining() {
        if(this.jobRecord?.Total_Material_Used__c && this.jobRecord?.Total_Materials_Used__c){
            return (this.jobRecord.Total_Material_Used__c - this.jobRecord.Total_Materials_Used__c).toFixed(2);
        }
        return '0.00';
    }

    get totalRemaining() {
        if(this.jobRecord?.Final_Quoted_Price__c && this.jobRecord?.Total_Actual_Cost__c){
            return (this.jobRecord.Final_Quoted_Price__c - this.jobRecord.Total_Actual_Cost__c).toFixed(2);
        }
        return '0.00';
    }

    // Gross Margin for Quoted
    get quotedGrossMargin() {
        if (!this.jobRecord?.Final_Quoted_Price__c) return 0;
        const margin = ((this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c))/this.jobRecord.Final_Quoted_Price__c) * 100;
        return parseFloat(margin.toFixed(2));
    }

    // Gross Margin for Actual (compared to quoted)
    get actualGrossMargin() {
        if (!this.jobRecord?.Total_Actual_Cost__c) return 0;
        const margin = ((this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Actual_Labor_Cost__c + this.jobRecord.Cost_of_Total_Material_Used__c))/this.jobRecord.Final_Quoted_Price__c) * 100;
        // This basically is 0% if actual is cost only, but if you want "profit on actual sold price" you need an actual revenue value
        return parseFloat(margin.toFixed(2));
    }

    // Gross Margin for Remaining budget
    get remainingGrossMargin() {
        if (!this.jobRecord?.Final_Quoted_Price__c || !this.jobRecord?.Total_Actual_Cost__c) return 0;
        const margin = ((this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Total_Labour_Cost__c + this.jobRecord.Total_Material_Cost__c))/this.jobRecord.Final_Quoted_Price__c) - ((this.jobRecord.Final_Quoted_Price__c - (this.jobRecord.Actual_Labor_Cost__c + this.jobRecord.Cost_of_Total_Material_Used__c))/this.jobRecord.Final_Quoted_Price__c) * 100;
        return parseFloat(margin.toFixed(2));
    }

    getMarginClass(margin) {
        if (margin > 5) {
            return 'margin-positive';
        } else if (margin >= -5 && margin <= 5) {
            return 'margin-neutral';
        } else {
            return 'margin-negative';
        }
    }

    get quotedMarginClass() {
        return this.getMarginClass(this.quotedGrossMargin);
    }

    get actualMarginClass() {
        return this.getMarginClass(this.actualGrossMargin);
    }

    get remainingMarginClass() {
        return this.getMarginClass(this.remainingGrossMargin);
    }

    // Dynamic Classes for Hours
    get actualHoursClass() {
        if (!this.jobRecord?.Quoted_Hours__c || !this.jobRecord?.Actual_Hours__c) return 'neutral-text';
        const quoted = this.jobRecord.Quoted_Hours__c;
        const actual = this.jobRecord.Actual_Hours__c;
        if (actual > quoted) return 'over-limit';
        if (actual >= quoted * 0.9) return 'near-limit';
        return 'within-limit';
    }

    // Dynamic Classes for Materials
    get actualMaterialsClass() {
        if (!this.jobRecord?.Total_Material_Used__c || !this.jobRecord?.Total_Materials_Used__c) return 'neutral-text';
        const quoted = this.jobRecord.Total_Material_Used__c;
        const actual = this.jobRecord.Total_Materials_Used__c;
        if (actual > quoted) return 'over-limit';
        if (actual >= quoted * 0.9) return 'near-limit';
        return 'within-limit';
    }

}