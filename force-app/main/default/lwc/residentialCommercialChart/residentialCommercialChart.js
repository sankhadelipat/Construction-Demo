import { LightningElement, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import getResidentialVsCommercialCounts from '@salesforce/apex/ResidentialCommercialChartController.getResidentialVsCommercialCounts';

export default class ResidentialCommercialChart extends LightningElement {
    chart;
    chartjsInitialized = false;
    @track legendItems = [];

    renderedCallback() {
        if (this.chartjsInitialized) return;
        this.chartjsInitialized = true;

        loadScript(this, ChartJS)
            .then(() => this.loadChart())
            .catch(error => console.error('Error loading Chart.js', error));
    }

    loadChart() {
        getResidentialVsCommercialCounts()
            .then(data => {
                if (this.chart) {
                    this.chart.destroy();
                }

                const ctx = this.template.querySelector('canvas.donut-chart').getContext('2d');

                // Extract labels, values, and quotes
                const labels = data.map(item => item.label);
                const values = data.map(item => item.count);
                const quotesByCategory = data.map(item => item.quotes || []);
                const total = values.reduce((a, b) => a + b, 0);

                const colors = ['#3b82f6', '#f87171'];

                // Legend items
                this.legendItems = labels.map((label, index) => ({
                    label,
                    percentage: total > 0 ? ((values[index] / total) * 100).toFixed(1) : 0,
                    colorStyle: `background-color: ${colors[index]};`
                }));

                // Chart
                this.chart = new window.Chart(ctx, {
                    type: 'doughnut',
                    data: {
                        labels,
                        datasets: [{
                            data: values,
                            backgroundColor: colors,
                            borderWidth: 0
                        }]
                    },
                    options: {
                        responsive: true,
                        plugins: {
                            legend: { display: false },
                            tooltip: {
                                callbacks: {
                                    label: (context) => {
                                        const index = context.dataIndex;
                                        const label = labels[index];
                                        const count = values[index];
                                        const quotes = quotesByCategory[index];

                                        let lines = [`${label}: ${count}`];
                                        quotes.forEach(q => lines.push(`• ${q}`));
                                        return lines;
                                    }
                                }
                            }
                        },
                        cutout: '70%'
                    }
                });
            })
            .catch(error => {
                console.error('Error fetching Residential vs Commercial data', error);
            });
    }
}