suppressPackageStartupMessages({library(readxl);library(mgcv);library(MASS);library(dlnm);library(lubridate)})
root <- normalizePath(file.path(dirname(gsub('~\\+~',' ',sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE)[1]))), '..'))
out <- file.path(root,'results');dir.create(out,showWarnings=FALSE)
d0 <- as.data.frame(read_excel(file.path(root,'data/NORO_GAM_v21_Raw_260520_2356.xlsx'),sheet='Weekly_FullData'))
# Final input (00_final_input.py): national weekly subtotals with week 53 folded into week 52,
# and precipitation with blank daily values coded as dry days. Exposure columns other than
# precipitation are taken unchanged from the workbook. Earlier definitions are kept for sensitivity.
fi <- read.csv(file.path(root,'data/final_input_panel.csv'))
stopifnot(nrow(fi)==nrow(d0), all(fi$year==d0$year), all(fi$week==d0$week), !is.unsorted(d0$year*100+d0$week))
stopifnot(max(abs(fi$precipitation_condobs-d0$precipitation))<1e-6)   # workbook precipitation = conditional mean
d0$cases_regional <- d0$cases; d0$cases <- fi$cases_final; d0$cases_week53_folded <- fi$cases_week53_folded
d0$precipitation_condobs <- d0$precipitation; d0$precipitation <- fi$precipitation_zero
lagit <- function(x,k) c(rep(NA,k), head(x, length(x)-k))
for(k in 0:8){ d0[[paste0('precipitation_lag',k)]] <- lagit(d0$precipitation,k); d0[[paste0('precipitation_condobs_lag',k)]] <- lagit(d0$precipitation_condobs,k) }
stopifnot(sum(d0$cases[d0$year>=2005&d0$year<=2024])==27458, sum(d0$cases_regional[d0$year>=2005&d0$year<=2024])==26621)
writeLines(names(d0),file.path(out,'input_columns.txt'))
lagcols <- unlist(lapply(c('avg_temp','humidity','pm10','precipitation'),function(v)paste0(v,'_lag',0:8)))
d <- d0[complete.cases(d0[,lagcols]) & d0$year>=2005 & d0$year<=2024,];d<-d[order(d$year,d$week),]
d$time_idx<-seq_len(nrow(d));d$period<-factor(ifelse(d$year<2020|d$year==2020&d$week<=8,'Pre','Post'),levels=c('Pre','Post'))
d$raw_cases<-d$cases; cap<-unname(quantile(d$cases,.99));d$capped<-pmin(d$cases,cap)
write.csv(d,file.path(out,'baseline_panel.csv'),row.names=FALSE)
print(c(N=nrow(d),Pre=sum(d$period=='Pre'),Post=sum(d$period=='Post'),total=sum(d$cases),cap=cap))
print(d[order(-d$cases),c('year','week','cases')][1:15,])
write.csv(d[order(-d$cases),c('year','week','cases','period')],file.path(out,'case_ranking.csv'),row.names=FALSE)
audit<-do.call(rbind,lapply(split(d0,d0$year),function(x)do.call(rbind,lapply(c('cases','avg_temp','humidity','pm10','precipitation'),function(v)data.frame(year=x$year[1],variable=v,n=nrow(x),NA_count=sum(is.na(x[[v]])),zeros=sum(x[[v]]==0,na.rm=TRUE),mean=mean(x[[v]],na.rm=TRUE))))))
write.csv(audit,file.path(out,'data_audit.csv'),row.names=FALSE)
make_event<-function(x,t){rl<-rle(x>t);rep(rl$values & rl$lengths>=2,rl$lengths)}
hw<-do.call(rbind,lapply(c(24,25,26,26.4,27,28),function(t){d$hw<-make_event(d$avg_temp,t);d$cases<-d$capped;m<-glm.nb(cases~hw+sin52+cos52+sin26+cos26+time_idx,data=d);s<-coef(summary(m))['hwTRUE',];data.frame(threshold=t,n=sum(d$hw),IRR=exp(s[1]),lo=exp(s[1]-1.96*s[2]),hi=exp(s[1]+1.96*s[2]),p=s[4])}))
print(hw);write.csv(hw,file.path(out,'baseline_heatwave.csv'),row.names=FALSE)
dln<-do.call(rbind,lapply(levels(d$period),function(per){dd<-d[d$period==per,];dd$cases<-dd$capped;dd$time_idx<-seq_len(nrow(dd));cb<-crossbasis(dd$avg_temp,lag=c(0,8),argvar=list(fun='lin'),arglag=list(fun='integer'));fit<-glm.nb(cases~cb+sin52+cos52+sin26+cos26+time_idx+humidity_lag7+pm10_lag8+precipitation_lag7,data=dd);pr<-crosspred(cb,fit,at=1,cen=0,cumul=TRUE);data.frame(period=per,lag=0:8,pct=(pr$cumRRfit[1,]-1)*100,lo=(pr$cumRRlow[1,]-1)*100,hi=(pr$cumRRhigh[1,]-1)*100)}))
print(dln[dln$lag==4,]);write.csv(dln,file.path(out,'baseline_dlnm.csv'),row.names=FALSE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
saveRDS(d,file.path(out,'baseline_panel.rds'))
