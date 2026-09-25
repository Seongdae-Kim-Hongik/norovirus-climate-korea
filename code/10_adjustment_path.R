suppressPackageStartupMessages({library(mgcv)})
# Adjustment path for the six high-temperature thresholds on the primary panel (uncapped counts):
# minimal (harmonics + linear trend) -> + period main effect -> + humidity/PM10/precipitation
# -> full (linear trend replaced by a penalized smooth trend). One estimation engine (mgcv, REML)
# for all four sets so that differences reflect the adjustment, not the estimator. Holm within each set.
root<-normalizePath(file.path(dirname(gsub('~\\+~',' ',sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE)[1]))), '..'));out<-file.path(root,'results');d<-readRDS(file.path(out,'baseline_panel.rds'));d$cases<-d$raw_cases
events<-function(x,t){r<-rle(x>t);rep(r$values&r$lengths>=2,r$lengths)}
rows<-list()
for(adj in c('minimal','plus_period','plus_climate','full'))for(t in c(24,25,26,26.4,27,28)){
 d$hw<-as.integer(events(d$avg_temp,t))
 f<-switch(adj,minimal=cases~hw+sin52+cos52+sin26+cos26+time_idx,plus_period=cases~hw+sin52+cos52+sin26+cos26+time_idx+period,plus_climate=cases~hw+sin52+cos52+sin26+cos26+time_idx+period+humidity_lag7+pm10_lag8+precipitation_lag7,full=cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+period+humidity_lag7+pm10_lag8+precipitation_lag7)
 m<-gam(f,data=d,family=nb(),method='REML');s<-summary(m)$p.table['hw',]
 rows[[length(rows)+1]]<-data.frame(adjustment=adj,threshold=t,event_weeks=sum(d$hw),IRR=exp(s[1]),lo=exp(s[1]-1.96*s[2]),hi=exp(s[1]+1.96*s[2]),p=s[4],converged=m$converged)
}
h<-do.call(rbind,rows);h$p_holm<-ave(h$p,h$adjustment,FUN=function(p)p.adjust(p,'holm'))
write.csv(h,file.path(out,'heat_adjustment_path.csv'),row.names=FALSE);print(h);cat('COMPLETE\n')
