# During the Render deploy of 2026-12-31 the old instance (code of 12-13) was still running jobs while the new one migrated, picked up
# the import jobs those migrations enqueued and failed them ("class Content::OrderCorpusImportJob doesn't exist"). Runs each lost
# import once more (the newest of each class) and drops the duplicates. Nothing to do where no job failed that way.
class RetryImportsLostInDeployOverlap < ActiveRecord::Migration[8.1]
  def up
    return unless defined?(SolidQueue::FailedExecution) && table_exists?(:solid_queue_failed_executions)

    lost = SolidQueue::FailedExecution.includes(:job).select { |f| f.exception_class == "ActiveJob::UnknownJobClassError" }
    lost.group_by { |f| f.job.class_name }.each_value do |fs|
      newest, *dupes = fs.sort_by { |f| f.job.created_at }.reverse
      newest.retry
      dupes.each { |f| f.job.destroy }
    end
  end

  def down; end
end
