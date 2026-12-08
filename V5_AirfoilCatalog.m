function [names, re, urls] = V5_AirfoilCatalog()
% UIUC Airfoil Coordinates Database, Selig-format directory.
names = {'NACA2412','NACA4412','NACA2408','E387','E193','E205', ...
    'SD7003','SD7032','SD7037','SD7062','AG24','AG35','AG36','S1223','FX63137'};
re = [20000 30000 50000 75000 100000 125000 150000 200000 300000];
base = 'https://m-selig.web.engr.illinois.edu/ads/coord/';
urls = cellfun(@(n)[base lower(n) '.dat'],names,'UniformOutput',false);
end
