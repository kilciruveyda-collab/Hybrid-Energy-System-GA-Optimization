clc;
clear;
clear functions
close all;

%% =========================================================
% HYBRID ENERGY SYSTEM OPTIMIZATION
% SIMPLE GENETIC ALGORITHM
% PV + BATTERY + GRID
%% =========================================================

%% =========================================================
% READ DATA
%% =========================================================

gen = readtable('Plant_1_Generation_Data.csv');

disp(head(gen))

%% =========================================================
% PV POWER GRAPH
%% =========================================================

figure

plot(gen.AC_POWER,'LineWidth',1.5)

title('PV Power Generation')
xlabel('Sample')
ylabel('AC Power')
grid on

%% =========================================================
% DAILY PV DATA (24 HOURS)
%% =========================================================

PV_raw = gen.AC_POWER;

% POSITIVE VALUES
PV = PV_raw(PV_raw > 0);

% FIRST 24 VALUES
PV = PV(1:24);

% NORMALIZATION
PV = PV ./ max(PV) * 300;

%% =========================================================
% LOAD PROFILE
%% =========================================================

Load = [40 38 35 34 36 45 ...
        60 75 90 100 110 120 ...
        125 130 120 115 110 100 ...
        95 90 80 70 60 50];

%% =========================================================
% SIMPLE GENETIC ALGORITHM
%% =========================================================

PopulationSize = 20;
MaxGeneration = 30;

% INITIAL POPULATION
Population = round(50 + rand(PopulationSize,1)*450);

BestCost = inf;
BestBattery = 0;
BestHistory = zeros(MaxGeneration,1);

for gen_num = 1:MaxGeneration

    Costs = zeros(PopulationSize,1);

    %% FITNESS CALCULATION

    for i = 1:PopulationSize

        BatteryCapacity = Population(i);

        Costs(i) = battery_cost_function(...
            BatteryCapacity,PV,Load);

    end

    % BEST SOLUTION

    [CurrentBestCost,index] = min(Costs);

    if CurrentBestCost < BestCost

        BestCost = CurrentBestCost;
        BestBattery = Population(index);

    end

    BestHistory(gen_num) = BestCost;
    %% SORT POPULATION

    [~,sortedIndex] = sort(Costs);

    Population = Population(sortedIndex);

    %% SELECTION

    Parents = Population(1:10);

    %% NEW GENERATION

    NewPopulation = Parents;

    while length(NewPopulation) < PopulationSize

        % RANDOM PARENTS
        p1 = Parents(randi(length(Parents)));
        p2 = Parents(randi(length(Parents)));

        % CROSSOVER
        child = round((p1+p2)/2);

        % MUTATION
        if rand < 0.2

            child = child + randi([-20 20]);

        end

        % LIMITS
        child = max(50,min(500,child));

        NewPopulation(end+1) = child;

    end

    Population = NewPopulation';

    fprintf('Generation = %d   Best Cost = %.2f\n',...
        gen_num,BestCost);

end

%% =========================================================
% RESULTS
%% =========================================================

disp('===================================')
disp('GA OPTIMIZATION RESULTS')
disp('===================================')

disp(['Optimal Battery Capacity: ',num2str(BestBattery)])
disp(['Minimum Cost: ',num2str(BestCost)])
%% =========================================================
% HIBRIT LOCAL SEARCH (EXTRA POINT)
%% =========================================================

step = 30;

bestLocal = BestBattery;
bestLocalCost = BestCost;

for x = BestBattery-step:1:BestBattery+step

    if x >= 50 && x <= 500

        c = battery_cost_function(x,PV,Load);

        if c < bestLocalCost
            bestLocalCost = c;
            bestLocal = x;
        end
    end
end

disp('===================================')
disp('HYBRID OPTIMIZATION RESULT')
disp('===================================')

disp(['Hybrid Battery Capacity: ',num2str(bestLocal)])
disp(['Hybrid Cost: ',num2str(bestLocalCost)])
%% =========================================================
% FINAL SYSTEM SIMULATION
%% =========================================================

BatteryCapacity = BestBattery;

T = 24;

SOC = zeros(1,T+1);
SOC(1) = 50;

Grid = zeros(1,T);

Price = 1.2 * ones(1,T);

for t = 1:T

    NetPower = PV(t) - Load(t);

    % EXCESS PV
    if NetPower > 0

        SOC(t+1) = min(SOC(t)+NetPower,BatteryCapacity);

    % POWER DEFICIT
    else

        deficit = abs(NetPower);

        % BATTERY SUPPLY
        if SOC(t) >= deficit

            SOC(t+1)=SOC(t)-deficit;
            Grid(t)=0;

        % GRID SUPPLY
        else

            Grid(t)=deficit-SOC(t);
            SOC(t+1)=0;

        end
    end
end

%% =========================================================
% PV vs LOAD GRAPH
%% =========================================================

figure

plot(PV,'LineWidth',2)
hold on
plot(Load,'LineWidth',2)

legend('PV Power','Load Demand')

xlabel('Hour')
ylabel('Power')

title('PV and Load Profile')

grid on

%% =========================================================
% BATTERY SOC GRAPH
%% =========================================================

figure

plot(SOC,'LineWidth',2)

xlabel('Hour')
ylabel('SOC')

title('Battery State of Charge')

grid on

%% =========================================================
% GRID USAGE GRAPH
%% =========================================================

figure

bar(Grid)

xlabel('Hour')
ylabel('Grid Power')

title('Grid Power Usage')

grid on

%% =========================================================
% COST ANALYSIS
%% =========================================================

BatteryRange = 50:10:500;

Costs = zeros(size(BatteryRange));

for i = 1:length(BatteryRange)

    Costs(i) = battery_cost_function(...
        BatteryRange(i),PV,Load);

end

figure

plot(BatteryRange,Costs,'LineWidth',2)

xlabel('Battery Capacity')
ylabel('Total Cost')

title('Battery Capacity Optimization')

grid on


%% RANDOM VS GA COMPARISON

RandomCosts = zeros(1,20);

for i = 1:20
    randBattery = randi([50 500]);
    RandomCosts(i) = battery_cost_function(randBattery,PV,Load);
end

figure
bar([mean(RandomCosts) BestCost])

set(gca,'XTickLabel',{'Random','GA'})

ylabel('Cost')
title('GA vs Random Optimization Comparison')
grid on

figure
plot(BestHistory,'LineWidth',2)
xlabel('Generation')
ylabel('Best Cost')
title('GA Convergence Curve')
grid on
%% =========================================================
% FITNESS FUNCTION
%% =========================================================

function Cost = battery_cost_function(BatteryCapacity,PV,Load)

T = 24;

SOC = zeros(1,T+1);
SOC(1)=50;

Grid = zeros(1,T);

Price = 1.2 * ones(1,T);

for t = 1:T

    NetPower = PV(t)-Load(t);

    % EXCESS PV
    if NetPower > 0

        SOC(t+1)=min(SOC(t)+NetPower,BatteryCapacity);

        % POWER DEFICIT
    else

        deficit=abs(NetPower);

        % BATTERY SUPPLY
        if SOC(t)>=deficit

            SOC(t+1)=SOC(t)-deficit;
            Grid(t)=0;

            % GRID SUPPLY
        else

            Grid(t)=deficit-SOC(t);
            SOC(t+1)=0;

        end
    end
end
%% TOTAL COST

% GRID ENERGY COST
GridCost = sum(Grid .* Price);

% BATTERY INVESTMENT COST
BatteryInvestment = BatteryCapacity * 0.5;

% TOTAL SYSTEM COST
Cost = GridCost + BatteryInvestment;

end