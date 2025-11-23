import { LightningElement } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import getQuoteStatusCounts from '@salesforce/apex/QuoteStatusChartController.getQuoteStatusCounts';

export default class QuoteStatusChart extends LightningElement {
    chart;
    chartjsInitialized = false;

    renderedCallback() {
        if (this.chartjsInitialized) return;
        this.chartjsInitialized = true;

        Promise.all([
            loadScript(this, ChartJS)
        ])
        .then(() => {
            this.loadChart();
        })
        .catch(error => {
            console.error('Error loading Chart.js', error);
        });
    }

    loadChart() {
        getQuoteStatusCounts()
            .then(data => {
                this.quoteData = data;

                if (this.chart) {
                    this.chart.destroy();
                }

                const ctx = this.template.querySelector('canvas.status-chart').getContext('2d');
                const labels = data.map(item => item.status);
                const values = data.map(item => item.count);

                this.chart = new window.Chart(ctx, {
                    type: 'bar',
                    data: {
                        labels: labels,
                        datasets: [{
                            label: 'Count',
                            data: values,
                            backgroundColor: [
                                '#a678de', '#85d3f2', '#f87171',
                                '#34d399', '#3b82f6', '#ef4444'
                            ],
                            barThickness: 40,
                            maxBarThickness: 50
                        }]
                    },
                    options: {
                        maintainAspectRatio: false,
                        responsive: true,
                        plugins: {
                            legend: { display: false },
                            tooltip: {
                                callbacks: {
                                    label: (context) => {
                                        const index = context.dataIndex;
                                        const status = labels[index];
                                        const count = values[index];
                                        const quotes = this.quoteData[index].quotes || [];

                                        // First line = status + count
                                        let lines = [`${status}: ${count}`];

                                        // Each quote name on new line
                                        quotes.forEach(q => lines.push(`• ${q}`));

                                        return lines;
                                    }
                                }
                            }
                        },
                        scales: {
                            x: {
                                title: {
                                    display: true,
                                    text: 'Quote Status'
                                },
                                ticks: { autoSkip: false },
                                grid: { display: false },
                                categoryPercentage: 0.5,
                                barPercentage: 0.8
                            },
                            y: {
                                beginAtZero: true,
                                title: {
                                    display: true,
                                    text: 'Number of Quotes'
                                }
                            }
                        }
                    }
                });
            })
            .catch(error => {
                console.error('Error fetching quote status data', error);
            });
    }
}